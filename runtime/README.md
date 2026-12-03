# Runtime --- Infraestrutura de execução

## Objetivo

Este diretório provisiona a infraestrutura AWS necessária para executar
o ToggleMaster.

Diferentemente de Bootstrap e Persistent, os recursos de Runtime têm
ciclo de vida temporário: podem ser provisionados para testes,
validações e demonstrações e destruídos quando não forem necessários,
preservando os recursos auxiliares.

## Recursos declarados

Sete módulos instanciados: network, iam, eks, dynamodb, sqs, rds e elasticache. O último plan confirmou `70 to add, 0 to change, 0 to destroy`. Runtime ainda não provisionado. Consulte o [README principal](../README.md) para parâmetros e decisões, e o [checkpoint](../DOCS/checkpoint.md) para pendências.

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
os containers de Secrets persistentes (suas versões são gerenciadas pelos módulos RDS e ElastiCache), os códigos-fonte dos microserviços ou seus
pipelines de build.

## Pré-provisionamento

Terraform 1.17.2 e AWS provider 6.72.0 conforme CLI; Random ~> 3.7. Configure `eks_public_access_cidrs` localmente, não versione tfvars com valores privados. CI IaC implementada (fmt, validate sem backend, TFLint, Checkov e Gitleaks). Antes do destroy, remover recursos criados por controllers, como ALB, e validar limpeza; preservar Persistent e Bootstrap.

## Situação consolidada — 03/12/2026 (CI #18)

- Bootstrap: cinco recursos provisionados; `bootstrap/lifecycle.tf` pendente de apply (uma adição esperada). Lifecycle: versões não correntes elegíveis após 90 dias e preservação das dez mais recentes; abortar multipart incompleto após sete dias. Sem expiração de versões correntes ou lock ativo.
- Persistent: 13 recursos provisionados, quatro Secrets (Auth, Flag, Targeting e Redis). Último plan: `No changes`. ECR e OIDC preservados.
- Runtime: `Plan: 70 to add, 0 to change, 0 to destroy` confirmado; ainda sem apply. Evolução: 61 + default SG + log group EKS + seis log groups RDS + versão do Secret Redis = 70.
- Network: auto-assign IP público desabilitado; default SG sem ingress/egress; VPC Flow Logs dispensados para laboratório.
- EKS: cinco categorias de logs, retenção de sete dias; endpoint privado e público restrito a IPv4 /32 validado via `cidrnetmask`; versão 1.36 em STANDARD_SUPPORT até agosto de 2027 conforme CLI. Add-ons e Pod Identity permanecem conforme arquitetura anterior; validar no apply.
- RDS: `copy_tags_to_snapshot = true`; exportação `postgresql` e `upgrade`; seis log groups `/aws/rds/instance/<identifier>/<log_type>` com sete dias de retenção. Dependência explícita dos log groups. Mantidos Single-AZ, sem backups automáticos, proteção de exclusão, IAM DB auth, Enhanced Monitoring, Performance Insights e logging integral de queries; exceções localizadas.
- Redis: quarto Secret `togglemaster/cache/redis`, outputs `redis_secret_arn` e `redis_secret_name`. Runtime gera token alfanumérico de 32 caracteres via `ephemeral.random_password.redis`, grava JSON `auth_token` por `secret_string_wo` e recupera versão exata via `ephemeral.aws_secretsmanager_secret_version.redis`. `auth_token_wo`, `auth_token_wo_version = var.credentials_version` (1) e estratégia SET; TLS obrigatório. ESO recebe ARN Redis junto aos três ARNs RDS via `concat`; nenhum wildcard. Output `elasticache_redis_url` não contém senha e não é URL autenticada pronta. Montar `rediss://:<token>@<endpoint>:6379` via ESO/Helm, confirmar cliente go-redis e testar conexão com e sem token. Não registrar token em logs, state ou outputs. Rotação periódica não implementada; atualização do Secret e serviço não é atômica.
- CI IaC: `.github/workflows/iac-ci.yml` e `.tflint.hcl`; matrix Terraform das três camadas, TFLint, Checkov, Gitleaks. Sem apply ou credenciais AWS na CI. Terraform 1.17.2 e AWS 6.72.0 conforme ambiente informado; Random ~>3.7 apenas Runtime, RDS e ElastiCache declaram >=3.7.0; lock files Windows/Linux. Exceção localizada TFLint para `default.redis7`. Checkov mantém `soft_fail: false` e exceções por recurso. Execução #18, commit `c83a7fb`, main, sucesso em 37s, seis jobs verdes, dois artefatos; Gitleaks “No leaks detected”. Evidência: screenshot em `DOCS/evidencias/iac-ci-18.webp`. Não é certificação de segurança nem prova de funcionamento AWS. Último SARIF disponível tinha seis falhas; execução final aprovada sem SARIF final inspecionado.
- Segurança residual: sem replicação S3, notificações e access logging; criptografia SSE-S3 preservada. ECR AES256 preservado para evitar substituição. Secrets com chave gerenciada AWS, sem rotação agendada; DynamoDB sem PITR e com criptografia padrão. Exceções KMS não significam ausência de criptografia. Verificar histórico de ZIPs e nunca publicar state, backups, planos ou valores privados.

## Ponto exato de retomada

Checkov encerrado na CI. Não refazer módulos. Revisar custos e quotas AWS, identidade administrativa, IP público atual /32, disponibilidade de tipos de instância e créditos. Primeiro aplicar somente o Bootstrap após confirmar uma adição (lifecycle), sem alterações/destruições; confirmar Persistent sem mudanças. Depois revisar novo plan Runtime (70 adições esperadas) e obter autorização explícita para apply. Não usar `-auto-approve`. Consulte [roteiro de provisionamento](../DOCS/provisionamento.md). Após apply, validar cluster, nodes, add-ons, Pod Identity, RDS, Redis autenticado/TLS, SQS e DynamoDB. Instalar controllers, ESO, metrics-server, KEDA, ArgoCD; Helm/GitOps, schemas SQL, imagens SHA, deploy e testes ponta a ponta. CI app continua com pendências de gates, dependências e vulnerabilidades; não presumir imagens disponíveis. Sem DLQ, Terragrunt ou mudanças de código não autorizadas. Evidenciar falha e sucesso de gates, custo e vídeo conforme enunciado.
