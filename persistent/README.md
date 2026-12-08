# Persistent --- Recursos auxiliares

## Objetivo

Este diretório gerencia recursos auxiliares do projeto ToggleMaster que
devem permanecer disponíveis independentemente da criação ou destruição
da infraestrutura Runtime.

A separação permite executar `terraform destroy` no Runtime sem incluir
os recursos gerenciados por este diretório.

## Recursos gerenciados

### Amazon ECR

Um repositório privado para cada microserviço:

-   `togglemaster-auth-service`
-   `togglemaster-flag-service`
-   `togglemaster-targeting-service`
-   `togglemaster-evaluation-service`
-   `togglemaster-analytics-service`

A configuração provisionada utiliza:

-   Tags de imagem imutáveis (`IMMUTABLE`).
-   Verificação de vulnerabilidades no envio (`scan_on_push`).
-   Criptografia AES-256 gerenciada pelo ECR.

As imagens devem ser identificadas por tags vinculadas ao commit,
evitando depender da tag `latest`.

### Identidade GitHub Actions

OIDC e role `ToggleMaster-GitHubActions-ECR-Publisher`, com confiança restrita à main do repositório de aplicação e permissões de publicação nos cinco ECRs. Push testado; imagens de teste removidas.

### AWS Secrets Manager

Três Secrets independentes, provisionados em 03/12/2026 (`3 added, 0 changed, 0 destroyed`): `togglemaster/database/auth`, `togglemaster/database/flag` e `togglemaster/database/targeting`. Outputs `database_secret_arns` e `database_secret_names`. A camada persistent gerencia os containers, enquanto o runtime gerencia versões e credenciais efêmeras. Não gravar valores em outputs ou código. Custo de referência anterior US$ 1,20/mês para três Secrets (quatro: US$ 1,60/mês, estimativa não atualizada), sem chamadas API; confirmar preços na estimativa final. `recovery_window_in_days = 0` é decisão de laboratório; exclusão definitiva assíncrona quando persistent for destruído.

## State

Backend remoto S3 `togglemaster-terraform-state-rm375819`, chave `persistent/terraform.tfstate`, região `us-east-2`, `encrypt = true`, `use_lockfile = true`. O state é independente de bootstrap e runtime. Não versionar state ou backups locais remanescentes da migração.

## Pré-requisitos

-   Terraform instalado.
-   AWS CLI instalado.
-   Credenciais AWS configuradas no ambiente local.
-   Permissões IAM para administrar os repositórios ECR e os secrets
    gerenciados.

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
terraform apply
```

Para consultar os outputs:

``` powershell
terraform output
```

## Operação e custos

Os recursos deste diretório foram separados do Runtime para evitar
recriação desnecessária e permitir que permaneçam disponíveis durante o
desenvolvimento.

Ainda assim, podem gerar custos: - ECR: armazenamento das imagens e
eventuais recursos associados. - Secrets Manager: cobrança por secrets
armazenados e chamadas de API, conforme a tabela de preços da AWS.

Acompanhe o armazenamento de imagens e configure políticas de ciclo de
vida do ECR quando os critérios de retenção estiverem definidos.

## Segurança

-   Manter os repositórios ECR privados.
-   Conceder acesso por IAM somente às identidades e pipelines
    necessários.
-   Não incluir valores de secrets no código, no Git ou em outputs
    Terraform.
-   Preferir integração das workloads com Secrets Manager por identidade
    IAM de workload, sem credenciais AWS estáticas.
-   Não habilitar permissões amplas apenas para simplificar os testes.

## Ciclo de vida e dependências

O Persistent pode ser provisionado independentemente do Runtime. O
Runtime e os pipelines de CI/CD poderão consumir os repositórios ECR e
os secrets conforme suas configurações.

Não executar `terraform destroy` neste diretório como parte da rotina de
desligamento do Runtime. A remoção desses recursos deve ser uma decisão
separada, considerando a necessidade de preservar imagens e secrets.

## Fora do escopo

Este diretório não gerencia o bucket S3 usado como backend do Runtime,
VPC, EKS, node groups, ALB, RDS, ElastiCache, DynamoDB, SQS ou deploy
das aplicações no Kubernetes.

## Situação atual — 03/12/2026

Quarto Secret `togglemaster/cache/redis` provisionado, outputs `redis_secret_arn` e `redis_secret_name`; 13 recursos gerenciados no total. Plan Persistent confirmou `No changes`. Runtime cria as quatro versões com credenciais efêmeras/write-only; ESO tem acesso somente aos quatro ARNs. KMS gerenciada AWS e ausência de rotação periódica justificadas nos dois recursos de Secret. ECR AES256 preservado, exceção localizada no recurso existente. CI #18 aprovada. Nenhuma ação de provisionamento pendente nesta camada, além de reconfirmar o plan.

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

## Validação após o destroy

Em 03/12/2026, o Runtime foi destruído integralmente (70 recursos, 8min53s, exit code 0). O plan subsequente do Persistent confirmou `No changes`, com os 13 recursos gerenciados preservados. Não foi necessário recriar repositórios, roles ou containers de Secrets.


## Alteração de Secrets e permissões — 08/12/2026

Foram adicionados somente dois containers de Secrets em `persistent/secrets-manager.tf`: `togglemaster/application/auth` e `togglemaster/application/evaluation`. Não há recursos de versão gerenciados para esses dois Secrets. Os valores operacionais serão cadastrados fora do Terraform. Mantida a chave AWS-managed e recovery_window_in_days=0 (exclusão sem recuperação). Outputs `application_secret_arns` e `application_secret_names` são mapas auth/evaluation; não expõem valores.

No runtime, `main.tf` consome os ARNs pelo remote state, `modules/iam/variables.tf` recebe map(string) e `modules/iam/main.tf` acrescenta values(var.application_secret_arns) ao concat de recursos da política ESO. As ações e associações Pod Identity permanecem iguais; escopo passa de quatro para seis ARNs exatos, sem wildcard novo. Não houve mudança de arquitetura.

Evidência: persistent plan 2/0/0 e apply 2/0/0; runtime plan 70/0/0 sem apply. CI após as alterações e permissões efetivas em execução ainda a confirmar. O plano do runtime foi exibido sem -out; gerar novo plano revisado antes do apply. ACM emitido manualmente fora do Terraform e CNAME Cloudflare também fora do state. Certificado público não exportável em us-east-2, domínio togglemaster.ferr-ai.dev. Preservar validação DNS e verificar validade a cada novo start; atualizar CNAME da aplicação após ALB ser criado. Não se deve incluir ACM nem DNS no destroy runtime.

