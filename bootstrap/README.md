# Bootstrap --- Terraform State Storage

## Objetivo

Este diretório provisiona o bucket Amazon S3 que será utilizado como
backend remoto do Terraform **Persistent e Runtime**.

O Bootstrap cria a dependência necessária ao state remoto. Ele não
provisiona rede, cluster Kubernetes ou recursos de aplicação.

## Recursos gerenciados

-   Bucket S3 `togglemaster-terraform-state-rm375819` para armazenar os states do Persistent e Runtime.

O bucket deve permanecer privado. O acesso é feito pela API da AWS,
utilizando credenciais e permissões IAM configuradas no ambiente de
execução do Terraform.

## State

O state do Bootstrap é **local**, pois o bucket que poderia armazená-lo
é justamente o recurso criado por este diretório.

Mantenha o arquivo `terraform.tfstate` gerado localmente em local seguro
e fora do controle de versão. Não o exclua: ele contém o vínculo entre a
configuração e o bucket gerenciado.

Persistent e Runtime utilizam chaves separadas no bucket: `persistent/terraform.tfstate` e `runtime/terraform.tfstate`, com encrypt e use_lockfile. O state local do Bootstrap é uma exceção ao requisito remoto que precisa ser documentada e avaliada na entrega.

## Pré-requisitos

-   Terraform instalado.
-   AWS CLI instalado.
-   Credenciais AWS configuradas no ambiente local.
-   Permissões IAM para criar e administrar o bucket S3.

Valide a identidade AWS:

``` powershell
aws sts get-caller-identity
```

## Configuração

A região é definida pela variável `aws_region`, atualmente com valor
padrão `us-east-2`.

O nome do bucket precisa ser globalmente único na AWS. Consulte o output
`state_bucket_name` após a criação para obter o nome efetivamente
utilizado.

## Execução

A partir deste diretório:

``` powershell
terraform init
terraform validate
terraform plan
terraform apply
```

Para consultar os outputs:

``` powershell
terraform output
```

## Segurança e operação

-   Não habilitar acesso público ao bucket.
-   Restringir o acesso por IAM às identidades que realmente precisam
    operar o Terraform.
-   Versionamento, criptografia AES256 e bloqueio de acesso público estão habilitados e gerenciados por Terraform.
-   Não armazenar credenciais AWS nos arquivos `.tf` ou no repositório.
-   Não versionar `terraform.tfstate`, arquivos de backup de state ou
    conteúdo sensível.

> **Atenção:** o bucket não deve ser destruído enquanto Persistent ou Runtime
> depender dele para armazenar seu state.

## Ciclo de vida e dependências

O Bootstrap deve ser executado antes da primeira inicialização do
backend remoto de Persistent e Runtime.

Para remover o bucket no encerramento do projeto, primeiro destrua a
infraestrutura Runtime, depois Persistent, e trate os states remotos conforme o procedimento de
teardown. Só então remova o bucket e o state local do Bootstrap, de
forma controlada.

## Fora do escopo

Este diretório não gerencia VPC, subnets, Internet Gateway, EKS, node
groups, RDS, ElastiCache, DynamoDB, SQS, ECR ou Secrets Manager.

## Situação atual — 03/12/2026

Seis recursos provisionados: bucket, public access block, SSE-S3, versioning, policy HTTPS e lifecycle. `bootstrap/lifecycle.tf` aplicado e confirmado via AWS CLI. Retenção de versões não correntes: 90 dias e dez versões mais recentes preservadas; multipart incompleto sete dias; sem expiração corrente. Exceções localizadas para replicação, notificações, access logging e KMS no recurso bucket. CI #18 aprovada. Consulte [provisionamento](../DOCS/provisionamento.md). Não destruir o bucket com states ativos.

## Validação do primeiro provisionamento — 03/12/2026

- Bootstrap: 6 recursos; Lifecycle confirmado pela AWS (90 dias, dez versões não correntes preservadas, multipart incompleto após sete dias).
- Persistent: 13 recursos; último plan sem alterações; cinco ECRs, OIDC e quatro Secrets preservados.
- Runtime: 70 recursos gerenciados provisionados em duas execuções (67 + 3). Plan posterior: `No changes. Your infrastructure matches the configuration.`
- Primeiro apply: conflito entre `password_wo` e `manage_master_user_password = false` nas três instâncias RDS. Removida somente a declaração `manage_master_user_password` de `runtime/modules/rds/main.tf`, preservando `password_wo` e `password_wo_version`. State preservado; novo plan: 3 add, 0 change, 0 destroy; segundo apply: 3 added, 0 changed, 0 destroyed. Nenhuma recriação planejada dos Secrets. A recuperação por versão efêmera permitiu concluir o provisionamento; autenticação efetiva ainda não testada.
- EKS Active, Kubernetes 1.36.5, dois nodes Ready em subnets privadas distintas, sem IP público, AL2023/containerd. Oito pods de sistema Running, zero restarts: CoreDNS 2/2, aws-node, kube-proxy e Pod Identity Agent com dois pods cada. Console mostrou seis associações Pod Identity (incluindo CNI); uso das credenciais por workloads ainda não testado.
- `aws eks update-kubeconfig` com alias `togglemaster-f3` e kubectl operacionais. Pod temporário BusyBox 1.36 criado e Ready; DNS externo via CoreDNS (172.20.0.10), HTTPS externo HTTP 200, pod removido. BusyBox informou que não valida certificado TLS; teste comprova conectividade, não validação de certificado. DNS de serviço interno não foi demonstrado separadamente.
- RDS (auth, flag, targeting), Redis, SQS e DynamoDB provisionados; outputs de endpoints disponíveis. Testes de autenticação, TLS do Redis, acesso SQL, operações SQS/DynamoDB e Pod Identity dos workloads adiados por decisão do usuário para o próximo start. Nenhum controller foi instalado no primeiro ciclo.
- Quotas consultadas: 16 vCPUs EC2 Standard On-Demand (4 desejadas, 6 máximas), 5 EIPs (1 para NAT), 40 instâncias RDS (3 planejadas); saldo informado US$ 153,xx antes do apply. Estimativa preliminar anterior US$ 12–14/dia, não orçamento oficial nem custo medido. Tempo total do apply não informado.
- CI IaC #18 (c83a7fb) aprovada antes da correção RDS; confirmar commit/push e nova CI dessa correção. Não confundir aprovação anterior com teste do novo HEAD.
- **Ponto de retomada (04/12/2026):** sanitização das imagens Docker e dependências dos cinco microserviços, com Runtime destruído. Primeiro destroy confirmado: 70 recursos destruídos em 00:08:53, exit code 0; `runtime state list` vazio e `persistent plan` sem alterações. Reprovisionamento integral após destroy ainda não testado. Verificar inventário AWS e custos residuais antes do próximo start; Bootstrap não foi revalidado após o destroy, mas não foi alvo da operação.

## Validação do isolamento

O destroy do Runtime foi concluído em 03/12/2026 (70 recursos, 8min53s, exit code 0). Bootstrap não foi alvo da operação; seu último estado confirmado contém seis recursos. Novo plan do Bootstrap e inventário AWS pós-destroy não foram apresentados.
