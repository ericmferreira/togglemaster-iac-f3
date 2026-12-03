# Runtime --- Infraestrutura de execução

## Objetivo

Este diretório provisiona a infraestrutura AWS necessária para executar
o ToggleMaster.

Diferentemente de Bootstrap e Persistent, os recursos de Runtime têm
ciclo de vida temporário: podem ser provisionados para testes,
validações e demonstrações e destruídos quando não forem necessários,
preservando os recursos auxiliares.

## Recursos previstos

A composição final será definida pelos módulos e recursos Terraform
implementados neste diretório. O escopo previsto inclui:

-   VPC, subnets, Internet Gateway, tabelas de rotas e security groups.
-   Amazon EKS e node groups.
-   Amazon RDS PostgreSQL para os serviços que utilizam PostgreSQL.
-   Amazon ElastiCache Redis.
-   Amazon DynamoDB (`ToggleMasterAnalytics`).
-   Amazon SQS.
-   Componentes de exposição da aplicação, incluindo AWS Load Balancer
    Controller e Application Load Balancer, conforme a implementação.

A lista acima representa o escopo planejado; consulte os arquivos
Terraform e os outputs para identificar o que está efetivamente
provisionado.

## State remoto

Este é o único diretório que utiliza o backend remoto S3.

O bucket é criado pelo Bootstrap. O Runtime utiliza uma chave própria:

``` hcl
terraform {
  backend "s3" {
    bucket       = "NOME-DO-BUCKET-CRIADO-PELO-BOOTSTRAP"
    key          = "runtime/terraform.tfstate"
    region       = "us-east-2"
    use_lockfile = true
  }
}
```

Substitua o placeholder pelo valor real do output `state_bucket_name` do
Bootstrap.

O backend deve ser configurado antes da primeira execução do Runtime.
Como o bucket já existe, inicialize o diretório com:

``` powershell
terraform init
```

Se o Runtime já tiver sido inicializado anteriormente com state local,
use `terraform init -migrate-state` para migrá-lo ao backend S3,
revisando a confirmação apresentada pelo Terraform.

O acesso ao bucket é privado e autenticado por IAM. Não é necessário
habilitar acesso público.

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
terraform apply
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
os secrets persistentes, os códigos-fonte dos microserviços ou seus
pipelines de build.
