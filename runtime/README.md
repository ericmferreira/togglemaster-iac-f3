# Runtime --- Infraestrutura de execução

## Objetivo

Este diretório provisiona a infraestrutura AWS necessária para executar
o ToggleMaster.

Diferentemente de Bootstrap e Persistent, os recursos de Runtime têm
ciclo de vida temporário: podem ser provisionados para testes,
validações e demonstrações e destruídos quando não forem necessários,
preservando os recursos auxiliares.

## Recursos declarados

Sete módulos instanciados: network, iam, eks, dynamodb, sqs, rds e elasticache. O primeiro plan confirmou 70 adições; provisionamento concluído em duas execuções (67 + 3), seguido de `No changes`. Destroy concluído: 70 recursos removidos em 8min53s, exit code 0. Consulte o [README principal](../README.md) para parâmetros e decisões, e o [checkpoint](../DOCS/checkpoint.md) para pendências.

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

- Bootstrap: seis recursos provisionados; `bootstrap/lifecycle.tf` aplicado e confirmado via AWS CLI. Lifecycle: versões não correntes elegíveis após 90 dias e preservação das dez mais recentes; abortar multipart incompleto após sete dias. Sem expiração de versões correntes ou lock ativo.
- Persistent: 13 recursos provisionados, quatro Secrets (Auth, Flag, Targeting e Redis). Último plan: `No changes`. ECR e OIDC preservados.
- Runtime: 70 recursos provisionados (67 + 3); plan posterior `No changes`. Destroy concluído: 70 recursos removidos em 8min53s, exit code 0. Evolução: 61 + default SG + log group EKS + seis log groups RDS + versão do Secret Redis = 70.
- Network: auto-assign IP público desabilitado; default SG sem ingress/egress; VPC Flow Logs dispensados para laboratório.
- EKS: cinco categorias de logs, retenção de sete dias; endpoint privado e público restrito a IPv4 /32 validado via `cidrnetmask`; versão 1.36 em STANDARD_SUPPORT até agosto de 2027 conforme CLI. Add-ons e agente Pod Identity saudáveis; autenticação dos workloads a testar.
- RDS: `copy_tags_to_snapshot = true`; exportação `postgresql` e `upgrade`; seis log groups `/aws/rds/instance/<identifier>/<log_type>` com sete dias de retenção. Dependência explícita dos log groups. Mantidos Single-AZ, sem backups automáticos, proteção de exclusão, IAM DB auth, Enhanced Monitoring, Performance Insights e logging integral de queries; exceções localizadas.
- Redis: quarto Secret `togglemaster/cache/redis`, outputs `redis_secret_arn` e `redis_secret_name`. Runtime gera token alfanumérico de 32 caracteres via `ephemeral.random_password.redis`, grava JSON `auth_token` por `secret_string_wo` e recupera versão exata via `ephemeral.aws_secretsmanager_secret_version.redis`. `auth_token_wo`, `auth_token_wo_version = var.credentials_version` (1) e estratégia SET; TLS obrigatório. ESO recebe ARN Redis junto aos três ARNs RDS via `concat`; nenhum wildcard. Output `elasticache_redis_url` não contém senha e não é URL autenticada pronta. Montar `rediss://:<token>@<endpoint>:6379` via ESO/Helm, confirmar cliente go-redis e testar conexão com e sem token. Não registrar token em logs, state ou outputs. Rotação periódica não implementada; atualização do Secret e serviço não é atômica.
- CI IaC: `.github/workflows/iac-ci.yml` e `.tflint.hcl`; matrix Terraform das três camadas, TFLint, Checkov, Gitleaks. Sem apply ou credenciais AWS na CI. Terraform 1.17.2 e AWS 6.72.0 conforme ambiente informado; Random ~>3.7 apenas Runtime, RDS e ElastiCache declaram >=3.7.0; lock files Windows/Linux. Exceção localizada TFLint para `default.redis7`. Checkov mantém `soft_fail: false` e exceções por recurso. Execução #18, commit `c83a7fb`, main, sucesso em 37s, seis jobs verdes, dois artefatos; Gitleaks “No leaks detected”. Evidência: screenshot em `DOCS/evidencias/iac-ci-18.webp`. Não é certificação de segurança nem prova de funcionamento AWS. Último SARIF disponível tinha seis falhas; execução final aprovada sem SARIF final inspecionado.
- Segurança residual: sem replicação S3, notificações e access logging; criptografia SSE-S3 preservada. ECR AES256 preservado para evitar substituição. Secrets com chave gerenciada AWS, sem rotação agendada; DynamoDB sem PITR e com criptografia padrão. Exceções KMS não significam ausência de criptografia. Verificar histórico de ZIPs e nunca publicar state, backups, planos ou valores privados.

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

## Encerramento do primeiro ciclo de vida — 03/12/2026

| Evidência | Resultado confirmado |
|---|---|
| Apply inicial e recuperação | 67 + 3 = 70 recursos criados |
| Plan após apply | No changes |
| Destroy | 70 destroyed |
| Duração do destroy | 00:08:53 (533 segundos) |
| Exit code | 0 |
| `terraform -chdir=runtime state list` | Sem saída; nenhum endereço no state |
| `terraform -chdir=persistent plan` | No changes; 13 recursos preservados |

```text
Destroy complete! Resources: 70 destroyed.
Tempo total: 00:08:53
Exit Code: 0
```

A separação das camadas foi validada na prática: os cinco ECRs, quatro containers de Secrets e recursos IAM/OIDC do Persistent permanecem gerenciados e sem divergências. Os seis recursos do Bootstrap não foram alvo do destroy; não foi executado novo plan dessa camada após a operação. O backend e o histórico de versões do state devem permanecer disponíveis. Versões antigas de Secrets e roles service-linked podem continuar existindo; state vazio não substitui inventário independente da AWS nem comprova custo zero. O tempo total do apply não foi medido. Recriação completa após destroy, autenticação RDS/Redis, DNS interno de serviço e permissões efetivas de workloads continuam pendentes.


## Alteração de Secrets e permissões — 08/12/2026

Foram adicionados somente dois containers de Secrets em `persistent/secrets-manager.tf`: `togglemaster/application/auth` e `togglemaster/application/evaluation`. Não há recursos de versão gerenciados para esses dois Secrets. Os valores operacionais serão cadastrados fora do Terraform. Mantida a chave AWS-managed e recovery_window_in_days=0 (exclusão sem recuperação). Outputs `application_secret_arns` e `application_secret_names` são mapas auth/evaluation; não expõem valores.

No runtime, `main.tf` consome os ARNs pelo remote state, `modules/iam/variables.tf` recebe map(string) e `modules/iam/main.tf` acrescenta values(var.application_secret_arns) ao concat de recursos da política ESO. As ações e associações Pod Identity permanecem iguais; escopo passa de quatro para seis ARNs exatos, sem wildcard novo. Não houve mudança de arquitetura.

Evidência: persistent plan 2/0/0 e apply 2/0/0; runtime plan 70/0/0 sem apply. CI após as alterações e permissões efetivas em execução ainda a confirmar. O plano do runtime foi exibido sem -out; gerar novo plano revisado antes do apply. ACM emitido manualmente fora do Terraform e CNAME Cloudflare também fora do state. Certificado público não exportável em us-east-2, domínio togglemaster.ferr-ai.dev. Preservar validação DNS e verificar validade a cada novo start; atualizar CNAME da aplicação após ALB ser criado. Não se deve incluir ACM nem DNS no destroy runtime.

