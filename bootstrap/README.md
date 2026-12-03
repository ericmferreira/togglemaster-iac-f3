# Bootstrap --- Terraform State Storage

## Objetivo

Este diretório provisiona o bucket Amazon S3 que será utilizado como
backend remoto do Terraform **Runtime**.

O Bootstrap cria a dependência necessária ao state remoto. Ele não
provisiona rede, cluster Kubernetes ou recursos de aplicação.

## Recursos gerenciados

-   Bucket S3 para armazenar o state do Runtime.

O bucket deve permanecer privado. O acesso é feito pela API da AWS,
utilizando credenciais e permissões IAM configuradas no ambiente de
execução do Terraform.

## State

O state do Bootstrap é **local**, pois o bucket que poderia armazená-lo
é justamente o recurso criado por este diretório.

Mantenha o arquivo `terraform.tfstate` gerado localmente em local seguro
e fora do controle de versão. Não o exclua: ele contém o vínculo entre a
configuração e o bucket gerenciado.

O state do Runtime será armazenado no bucket criado aqui, em uma chave
separada.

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
-   Recomenda-se habilitar versionamento e criptografia do bucket e
    manter o bloqueio de acesso público.
-   Não armazenar credenciais AWS nos arquivos `.tf` ou no repositório.
-   Não versionar `terraform.tfstate`, arquivos de backup de state ou
    conteúdo sensível.

> **Atenção:** o bucket não deve ser destruído enquanto o Runtime
> depender dele para armazenar seu state.

## Ciclo de vida e dependências

O Bootstrap deve ser executado antes da primeira inicialização do
backend remoto do Runtime.

Para remover o bucket no encerramento do projeto, primeiro destrua a
infraestrutura Runtime e trate o state remoto conforme o procedimento de
teardown. Só então remova o bucket e o state local do Bootstrap, de
forma controlada.

## Fora do escopo

Este diretório não gerencia VPC, subnets, Internet Gateway, EKS, node
groups, RDS, ElastiCache, DynamoDB, SQS, ECR ou Secrets Manager.
