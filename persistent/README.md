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

A configuração planejada utiliza:

-   Tags de imagem imutáveis (`IMMUTABLE`).
-   Verificação de vulnerabilidades no envio (`scan_on_push`).
-   Criptografia AES-256 gerenciada pelo ECR.

As imagens devem ser identificadas por tags vinculadas ao commit,
evitando depender da tag `latest`.

### AWS Secrets Manager

Armazenará os secrets necessários à execução das aplicações e/ou
integração da infraestrutura.

A lista de secrets, seus nomes, valores e políticas de acesso deve ser
documentada quando for definida. Não colocar valores secretos em
arquivos Terraform versionados, outputs ou documentação.

## State

O state deste diretório é **local**.

Ele é independente do state do Bootstrap e do Runtime. Preserve o
arquivo `terraform.tfstate` local em local seguro e fora do controle de
versão.

Este diretório não utiliza o bucket S3 de Terraform State como backend.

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
