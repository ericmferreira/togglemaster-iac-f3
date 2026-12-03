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
