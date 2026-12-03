# Runtime --- Infraestrutura de execução

## Objetivo

Este diretório provisiona a infraestrutura AWS necessária para executar
o ToggleMaster.

Diferentemente de Bootstrap e Persistent, os recursos de Runtime têm
ciclo de vida temporário: podem ser provisionados para testes,
validações e demonstrações e destruídos quando não forem necessários,
preservando os recursos auxiliares.

## Recursos declarados

Sete módulos instanciados: network, iam, eks, dynamodb, sqs, rds e elasticache. O plan anterior ao hardening confirmou `61 to add, 0 to change, 0 to destroy`; após Network e EKS são esperadas 63 adições, a reconfirmar. Runtime ainda não provisionado. Consulte o [README principal](../README.md) para parâmetros e decisões, e o [checkpoint](../DOCS/checkpoint.md) para pendências.

## State remoto

Backend S3 `togglemaster-terraform-state-rm375819`, chave `runtime/terraform.tfstate`, região `us-east-2`, `encrypt = true`, `use_lockfile = true`. Persistent também utiliza backend remoto, em chave distinta. `data.tf` recupera os ARNs dos Secrets persistentes por remote state. Bootstrap conserva seu próprio state local.

## Pré-requisitos

-   Bootstrap executado e bucket S3 disponível.
-   Terraform e AWS CLI instalados.
-   Credenciais AWS configuradas no ambiente local.
-   Permissões IAM para provisionar e administrar os recursos previstos.
-   Recursos Persistent disponíveis quando forem necessários, como ECR e
    Secrets Manager.

Valide a identidade AWS:

``` powershell
aws sts get-caller-identity
```

## Execução

A partir deste diretório:

``` powershell
terraform init
terraform validate
terraform plan
# Apply somente após autorização, revisão de custos e do plano.
# terraform apply
```

Para consultar os outputs:

``` powershell
terraform output
```

## Ciclo de vida

O Runtime pode ser criado para uma sessão de trabalho e destruído quando
a infraestrutura não for mais necessária.

Antes de destruir:

1.  Verifique se não há testes ou demonstrações em andamento.
2.  Confirme quais recursos serão removidos pelo
    `terraform plan -destroy`.
3.  Considere dados persistidos em bancos e serviços gerenciados.
4.  Execute o destroy somente após revisar o plano.

``` powershell
terraform plan -destroy
terraform destroy
```

A destruição do Runtime não deve remover o bucket S3 do Bootstrap nem os
recursos gerenciados pelo Persistent.

## Segurança e custos

-   Não publicar o state remoto nem conceder acesso público ao bucket.
-   Restringir o acesso ao state por IAM.
-   Não armazenar credenciais estáticas nos manifests, imagens ou
    arquivos Terraform.
-   Utilizar Secrets Manager e identidade IAM de workload para fornecer
    secrets às aplicações.
-   Monitorar custos dos recursos provisionados, especialmente EKS,
    instâncias, RDS, ElastiCache, load balancers e componentes de rede.
-   Destruir os recursos de Runtime quando não forem necessários,
    observando os dados que precisem ser preservados.

## Dependências

-   **Bootstrap:** fornece o bucket S3 utilizado como backend remoto.
-   **Persistent:** fornece os repositórios ECR e os secrets consumidos
    pelo ambiente.
-   **GitOps/Helm:** configura o deploy das aplicações no cluster, mas
    não substitui o gerenciamento da infraestrutura AWS feito aqui.

## Fora do escopo

Este diretório não gerencia o bucket S3 de state, os repositórios ECR,
os containers de Secrets persistentes (suas versões são gerenciadas pelo módulo RDS), os códigos-fonte dos microserviços ou seus
pipelines de build.

## Pré-provisionamento

Terraform 1.17.2 e AWS provider 6.72.0 conforme CLI; Random ~> 3.7. Configure `eks_public_access_cidrs` localmente, não versione tfvars com valores privados. CI IaC implementada (fmt, validate sem backend, TFLint, Checkov e Gitleaks). Antes do destroy, remover recursos criados por controllers, como ALB, e validar limpeza; preservar Persistent e Bootstrap.

## Situação consolidada — 03/12/2026

- Bootstrap: 5 recursos gerenciados, provisionados e validados na AWS; bucket preservado. Block Public Access e SSE-S3 AES256 importados; versionamento Enabled e policy DenyInsecureTransport aplicados (2 added, 0 changed, 0 destroyed). PolicyStatus.IsPublic=false. Backup local preservado fora do Git; state remoto versionado a partir da habilitação. Não destruir Bootstrap enquanto houver dependentes.
- Persistent: 12 recursos gerenciados, incluindo três Secrets sem credenciais iniciais; ECR e OIDC preservados. Runtime não foi aplicado.
- Runtime: último plan explicitamente confirmado antes das mudanças Network/EKS: 61 adições. Após adoção do default SG e criação do log group, baseline esperado 63 adições, zero alterações/destruições; confirmar novo plan (não inferir confirmação).
- IAM: ESO restrito aos três ARNs do Persistent via remote state; policies SQS/DynamoDB recebem outputs dos módulos (sem ARNs fixos); alterações validadas com plan 61 e commits confirmados. Sem novas roles. Tags do node group herdadas do provider Runtime; `verisons.tf` renomeado e backend vazio do EKS removido; usuário confirmou correções e commit.
- Network: `map_public_ip_on_launch = false` em todas as subnets; públicas continuam públicas pelas rotas; NAT usa EIP. `aws_default_security_group.main` com ingress/egress vazios. VPC Flow Logs omitidos com exceção CKV2_AWS_11 para laboratório temporário. SARIF confirma ausência de falhas ativas Network.
- EKS: logs api, audit, authenticator, controllerManager, scheduler; `logging.tf` cria `/aws/eks/${var.cluster_name}/cluster` com retenção 7 dias e dependência explícita do cluster. Validação IPv4 /32 não vazia via `try(cidrnetmask(cidr) == "255.255.255.255", false)`. Endpoint público restrito e privado habilitado. Versão 1.36 em STANDARD_SUPPORT confirmada pela CLI (até agosto de 2027; patch 1.36.5). Defaults dos add-ons confirmados: vpc-cni v1.22.4-eksbuild.14, coredns v1.14.7-eksbuild.35, kube-proxy v1.36.0-eksbuild.65, agent v1.4.1-eksbuild.3. Não fixados no código. Ordem agente/CNI antes dos nodes, CoreDNS/kube-proxy depois, ainda depende de teste real.
- CI IaC: `.github/workflows/iac-ci.yml`, `.tflint.hcl`; push/PR main e workflow_dispatch; seis jobs independentes: Terraform matrix bootstrap/persistent/runtime (fmt, init -backend=false -input=false -lockfile=readonly, validate), TFLint, Checkov e Gitleaks. Sem credenciais AWS ou apply. Repository Variables TERRAFORM_VERSION=1.17.2 e TFLINT_VERSION=v0.64.0 (valores definidos no fluxo; conferir configurações efetivas se necessário). TF_IN_AUTOMATION removido. Plugin AWS 0.50.0; Terraform preset recommended. Checkov bloqueante, CLI + SARIF `checkov-results.sarif`, artefato 30 dias; upload-sarif@v4 proposto para Code Scanning com security-events: write no job. Não confundir artefato confirmado com ingestão no dashboard, ainda não verificada. Repositório acadêmico pode ser público por decisão do usuário; verificar histórico do ZIP antes de expor dados sensíveis.
- CI: corrigidos warnings de version constraints (roots Terraform >=1.17.2, AWS 6.72.0; filhos mínimos >=6.72.0; RDS também Random >=3.7.0), Random indevidamente copiado para Bootstrap/Persistent removido, lock files atualizados para Windows/Linux; Random ~>3.7 exclusivamente Runtime. Exceção localizada TFLint para default.redis7 no root runtime, sem criar parameter group. fmt executado novamente após comentário. Usuário confirmou sucesso dos cinco jobs não Checkov; último SARIF confirma scanner funcional e falhas ativas restantes.
- Segurança de repositório: ZIP excluído localmente; remoção do histórico e inspeção de conteúdo sensível não comprovadas. Não tornar pública informação sensível; se exposição de credenciais for confirmada, revogar/rotacionar e tratar histórico. Não incluir arquivos state/tfvars/plan/backups/ZIP no Git. Gitleaks verde não prova ausência de dados sensíveis em ZIPs históricos.
- Commits Network/EKS: usuário deseja um commit por módulo; não presumir commits finais efetuados. Conferir `git status` e `git log` antes de registrar novos commits.

Consulte [checkpoint Checkov](../DOCS/checkov-checkpoint.md). Próximo módulo: RDS.
