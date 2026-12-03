# Runtime --- Infraestrutura de execução

## Objetivo

Este diretório provisiona a infraestrutura AWS necessária para executar
o ToggleMaster.

Diferentemente de Bootstrap e Persistent, os recursos de Runtime têm
ciclo de vida temporário: podem ser provisionados para testes,
validações e demonstrações e destruídos quando não forem necessários,
preservando os recursos auxiliares.

## Recursos declarados

Sete módulos instanciados: network, iam, eks, dynamodb, sqs, rds e elasticache. O último plan confirmou `61 to add, 0 to change, 0 to destroy`. Runtime ainda não provisionado. Consulte o [README principal](../README.md) para parâmetros e decisões, e o [checkpoint](../DOCS/checkpoint.md) para pendências.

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

Terraform 1.17.2 e AWS provider 6.72.0 conforme CLI; Random ~> 3.7. Configure `eks_public_access_cidrs` localmente, não versione tfvars com valores privados. CI IaC (fmt, validate sem backend, TFLint, Checkov e proposta de Gitleaks) ainda pendente. Antes do destroy, remover recursos criados por controllers, como ALB, e validar limpeza; preservar Persistent e Bootstrap.
