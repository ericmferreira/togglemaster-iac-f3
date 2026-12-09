#Requires -Version 5.1
[CmdletBinding()]
param(
    [string]$ClusterName = 'togglemaster-eks',
    [string]$Region = 'us-east-2',
    [ValidateRange(1,5)][int]$MaxAttempts = 3
)

$ErrorActionPreference = 'Stop'
# Handle native exit codes explicitly, including in PowerShell 7.
$PSNativeCommandUseErrorActionPreference = $false

function Invoke-Native {
    param([string]$Executable, [string[]]$Arguments)
    & $Executable @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Executable failed (exit code $LASTEXITCODE)."
    }
}

function Invoke-WithRetry {
    param([string]$Name, [scriptblock]$Action)
    for ($attempt = 1; $attempt -le $MaxAttempts; $attempt++) {
        Write-Host "[$attempt/$MaxAttempts] $Name" -ForegroundColor Cyan
        try {
            & $Action
            return
        }
        catch {
            if ($attempt -eq $MaxAttempts) { throw }
            Write-Warning "$Name failed: $($_.Exception.Message). Retrying in 10 seconds."
            Start-Sleep -Seconds 10
        }
    }
}

foreach ($tool in @('aws','kubectl','helm')) {
    if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
        throw "Required executable not found: $tool"
    }
}

Invoke-Native aws @('eks','update-kubeconfig','--name',$ClusterName,'--region',$Region)
$vpcId = (Invoke-Native aws @('eks','describe-cluster','--name',$ClusterName,'--region',$Region,'--query','cluster.resourcesVpcConfig.vpcId','--output','text')).Trim()
if ($vpcId -notmatch '^vpc-[0-9a-f]+$') { throw "Invalid VPC ID: $vpcId" }

# Pin all subsequent Kubernetes and Helm operations to this cluster.
$context = (Invoke-Native kubectl @('config','current-context')).Trim()
Invoke-WithRetry 'EKS API connectivity' {
    Invoke-Native kubectl @('--context',$context,'get','nodes','--request-timeout=20s')
}

$repositories = [ordered]@{
    'metrics-server'   = 'https://kubernetes-sigs.github.io/metrics-server/'
    'eks'              = 'https://aws.github.io/eks-charts'
    'external-secrets' = 'https://charts.external-secrets.io'
    'kedacore'         = 'https://kedacore.github.io/charts'
    'argo'             = 'https://argoproj.github.io/argo-helm'
}
foreach ($repo in $repositories.GetEnumerator()) {
    Invoke-WithRetry "Helm repository: $($repo.Key)" {
        Invoke-Native helm @('repo','add',$repo.Key,$repo.Value,'--force-update')
    }
}
Invoke-WithRetry 'Update Helm repositories' { Invoke-Native helm @('repo','update') }

$components = @(
    @{
        Name = 'metrics-server'; Chart = 'metrics-server/metrics-server'
        Namespace = 'kube-system'; Version = '3.14.0'
        Options = @('--set','replicas=1')
    },
    @{
        Name = 'aws-load-balancer-controller'; Chart = 'eks/aws-load-balancer-controller'
        Namespace = 'kube-system'; Version = '3.7.1'
        Options = @('--set',"clusterName=$ClusterName",'--set',"region=$Region",'--set',"vpcId=$vpcId",'--set','serviceAccount.create=true','--set','serviceAccount.name=aws-load-balancer-controller','--set','replicaCount=1')
    },
    @{
        Name = 'external-secrets'; Chart = 'external-secrets/external-secrets'
        Namespace = 'external-secrets'; Version = '2.15.0'
        Options = @('--set','installCRDs=true','--set','serviceAccount.create=true','--set','serviceAccount.name=external-secrets')
    },
    @{
        Name = 'keda'; Chart = 'kedacore/keda'
        Namespace = 'keda'; Version = '2.21.1'
        Options = @('--set','serviceAccount.operator.create=true','--set','serviceAccount.operator.name=keda-operator')
    },
    @{
        Name = 'argocd'; Chart = 'argo/argo-cd'
        Namespace = 'argocd'; Version = '10.20.6'
        Options = @('--set','dex.enabled=false','--set','notifications.enabled=false')
    }
)

foreach ($component in $components) {
    $helmArguments = @('upgrade','--install',$component.Name,$component.Chart,
        '--namespace',$component.Namespace,'--create-namespace',
        '--version',$component.Version,'--kube-context',$context,
        '--wait','--timeout','5m') + $component.Options
    Invoke-WithRetry "Install/upgrade $($component.Name)" {
        Invoke-Native helm $helmArguments
    }
}

Invoke-Native helm @('list','-A','--kube-context',$context)
Invoke-Native kubectl @('--context',$context,'get','pods','-A')
Write-Host 'Kubernetes bootstrap completed.' -ForegroundColor Green
