# ToggleMaster — Infraestrutura como Código | Fase 3

**Atualização:** 03/12/2026 — CI IaC aprovada; 70 adições confirmadas no plan. Runtime ainda não provisionado.

Este repositório contém a infraestrutura AWS utilizada na Fase 3 do Tech Challenge da Pós-Tech em DevOps & Cloud Architecture. A aplicação e os workflows de CI estão no repositório `togglemaster-app-f3`. A separação permite evoluir o código e a infraestrutura de forma independente.

## Arquitetura e ciclo de vida

| Camada | Finalidade | Situação |
|---|---|---|
| `bootstrap` | Bucket S3 do Terraform state | Provisionado |
| `persistent` | Cinco ECRs, OIDC/role de publicação e quatro Secrets | Provisionado e integração testada |
| `runtime` | Rede, IAM do cluster, EKS, bancos, cache e mensageria | Declarado; plan 70 confirmado; sem apply |

```text
bootstrap/
persistent/
runtime/
├── modules/
│   ├── network/
│   ├── iam/
│   ├── eks/
│   ├── dynamodb/
│   ├── sqs/
│   ├── rds/
│   └── elasticache/
├── backend.tf
├── main.tf
├── variables.tf
└── outputs.tf
DOCS/
├── checkpoint.md
└── documentacao-fase3.md
```

Helm, controllers e GitOps ainda não foram implantados. Os sete módulos Terraform estão instanciados no runtime. O plan não comprova funcionamento na AWS.

## Estado Terraform

Região: `us-east-2`. Bucket: `togglemaster-terraform-state-rm375819`.

| Camada | State |
|---|---|
| Bootstrap | Local, preservar backup seguro fora do Git |
| Persistent | `persistent/terraform.tfstate` no S3 |
| Runtime | `runtime/terraform.tfstate` no S3 |

Os backends remotos utilizam `encrypt = true` e `use_lockfile = true`. Não há tabela DynamoDB para locking. O `.gitignore` exclui states, backups, planos, `.terraform` e arquivos de variáveis com valores locais; os lockfiles de providers devem permanecer versionados. Não publicar credenciais ou state. Versionamento, bloqueio público, SSE-S3 e policy HTTPS estão gerenciados e validados no Bootstrap.

## Persistent

Os ECRs `togglemaster-auth-service`, `togglemaster-flag-service`, `togglemaster-targeting-service`, `togglemaster-evaluation-service` e `togglemaster-analytics-service` utilizam tags imutáveis, scan on push e criptografia AES256. A role `ToggleMaster-GitHubActions-ECR-Publisher` utiliza OIDC com confiança restrita ao repositório de aplicação e à branch main, e permissões de publicação limitadas aos ECRs. A permissão `ecr:BatchGetImage` foi incluída. Não há necessidade de Access Keys permanentes no GitHub Actions.

O push dos cinco serviços foi testado com flexibilização temporária do gate Trivy, posteriormente restaurado. As imagens do teste foram removidas; não assumir que existem imagens prontas para deployment.

## Runtime — Network

VPC `10.0.0.0/16`, com DNS habilitado e quatro subnets:

| Subnet | AZ | CIDR |
|---|---|---|
| public_a | us-east-2a | 10.0.10.0/24 |
| public_b | us-east-2b | 10.0.20.0/24 |
| private_a | us-east-2a | 10.0.100.0/24 |
| private_b | us-east-2b | 10.0.200.0/24 |

Internet Gateway e rotas públicas; NAT Gateway único com Elastic IP em `public_a` para saída das subnets privadas. O NAT único reduz custos frente a um NAT por AZ, mas introduz dependência de uma AZ e possível tráfego inter-AZ. Tags de descoberta de load balancers nas subnets; outputs `vpc_id`, `subnet_ids`, `public_subnet_ids` e `private_subnet_ids`.

## Runtime — IAM e EKS

O cluster `togglemaster-eks` foi declarado com versão configurável (default informado durante implementação: `1.36`, suporte padrão confirmado pela CLI; criação a confirmar no apply), endpoints privado e público, acesso público restrito pelo CIDR configurado, autenticação `API`, bootstrap administrativo do criador e política de suporte STANDARD. Os add-ons padrão não são instalados automaticamente.

Managed Node Group em subnets privadas: AL2023 x86_64, `ON_DEMAND`, `m7i-flex.large`, disco de 30 GiB, min/desired 2, max 3. A escolha foi baseada na consulta de tipos elegíveis da conta e na necessidade de capacidade para cinco serviços e operadores. Elegibilidade não garante gratuidade ou disponibilidade. Não foi implementado autoscaler de nodes.

Managed add-ons declarados: `eks-pod-identity-agent`, `vpc-cni`, `kube-proxy` e `coredns`. O node group depende do agente e do CNI; CoreDNS e kube-proxy foram declarados após os nodes. A ordem e a saúde efetiva precisam ser verificadas no apply. Versões dos add-ons não fixadas explicitamente.

| Namespace | Service Account | Permissão principal |
|---|---|---|
| kube-system | aws-node | VPC CNI (associação no add-on) |
| kube-system | aws-load-balancer-controller | Gerenciamento de load balancers |
| external-secrets | external-secrets | Leitura de secrets |
| togglemaster | evaluation-service | SQS SendMessage |
| togglemaster | analytics-service | SQS ReceiveMessage/DeleteMessage e DynamoDB PutItem |
| keda | keda-operator | SQS GetQueueAttributes |

As roles de cluster e nodes são separadas das roles dos Pods. Os nomes de Service Accounts são contratos para os futuros Helm Charts, ainda não validados em execução. Acesso administrativo adicional foi dispensado nesta etapa; usar identidade IAM apropriada, preferencialmente federada, e não a conta root para operação rotineira. Outputs do EKS expõem nome, ARN, endpoint, versão, security group e dados do node group.

## Runtime — DynamoDB

Tabela `ToggleMasterAnalytics`, chave `event_id` do tipo `S`, sem sort key ou índices secundários. O esquema foi confirmado no README e no `app.py` do analytics-service. Billing `PAY_PER_REQUEST`, criptografia padrão AWS, PITR e deletion protection desabilitados para o laboratório descartável. A tabela anterior não existe (`list-tables` retornou lista vazia). Nenhuma importação será necessária. A aplicação usa `AWS_DYNAMODB_TABLE`, `AWS_REGION` e `AWS_SQS_URL`, com cadeia padrão de credenciais boto3. O IAM recebe o ARN efetivo da tabela pelo output do módulo.

## Runtime — SQS

Uma fila Standard `analytics-queue`, conforme o requisito de mensageria da Fase 3. Sem DLQ ou redrive (decisão explícita de escopo). Visibility timeout 60 s, retenção 345600 s (4 dias), long polling 20 s, criptografia SSE-SQS. O Evaluation publica eventos; Analytics consome até 10 mensagens por chamada, grava no DynamoDB e exclui a mensagem após sucesso. KEDA consulta atributos da fila. Entrega at-least-once e UUID novo por processamento podem gerar duplicidades; idempotência é limitação da aplicação, não será corrigida no IaC. Validar tempo de processamento dos lotes. Outputs nome, URL e ARN.

## Runtime — RDS PostgreSQL e credenciais

Três instâncias privadas independentes, compartilhando DB Subnet Group e Security Group de ingresso TCP 5432 a partir do SG do EKS.

| Serviço | Identifier | Database | Usuário inicial |
|---|---|---|---|
| Auth | togglemaster-auth-db | auth_db | auth_admin |
| Flag | togglemaster-flag-db | flags_db | flag_admin |
| Targeting | togglemaster-targeting-db | targeting_db | targeting_admin |

PostgreSQL 16.16, db.t4g.micro, 20 GiB gp3 criptografado por instância, Single-AZ, sem exposição pública, backups 0 dias, sem snapshot final ou deletion protection, auto minor upgrade e Extended Support desabilitado. Configurações de laboratório descartável; classe/versão/storage confirmados pela listagem de opções AWS, não gratuidade. Os três schemas existentes em `db/init.sql` precisam ser inicializados no deploy, sem provisionadores SQL no Terraform. O uso inicial dos usuários administrativos nas aplicações é uma simplificação a revisar.

Os containers dos Secrets `togglemaster/database/{auth,flag,targeting}` foram provisionados em persistent (3 adicionados, 0 alterados/destruídos). Runtime recupera os ARNs via `data.terraform_remote_state.persistent`; provider Random `~> 3.7` e Terraform 1.17.2/AWS 6.72.0 conforme CLI relatada. O módulo RDS usa `ephemeral.random_password` (32 caracteres alfanuméricos), `aws_secretsmanager_secret_version.secret_string_wo`, leitura efêmera por `version_id` e `aws_db_instance.password_wo`. `credentials_version` controla alterações. A intenção é não persistir senhas em state/plan; verificar no apply. O Secret armazena username/password/dbname; endpoint sai em output não sensível. A composição de DATABASE_URL e ESO ainda não foi implementada. A versão corrente pode permanecer no Secret após destroy do runtime, mas a credencial não acessará o banco destruído; nova criação deverá gerar outra senha. Rotação não atômica, não automatizada; testar reaplicação, substituição e falhas parciais.

## Runtime — ElastiCache

Redis OSS 7.1, `cache.t4g.micro`, `default.redis7`, replication group `togglemaster-redis` com um único node, sem réplicas, failover ou Multi-AZ. Subnet group privado; SG de ingresso TCP 6379 a partir do SG EKS. Criptografia em repouso e TLS obrigatório (`rediss://`); AUTH Token configurado via credencial efêmera e write-only, ainda sem teste operacional. Retenção de snapshots 0. A aplicação usa Redis como cache recuperável. A versão 7.1 foi confirmada via CLI; a consulta de oferta de node falhou porque a operação indicada não existe. Confirmar disponibilidade efetiva no provisionamento. Outputs ID, ARN, endpoint primário, porta, URL TLS e SG/subnet group. Validar cliente e CA no deploy.

## Validação e uso

Executar a partir da raiz do repositório, com credenciais AWS adequadas e variáveis locais configuradas:

```powershell
terraform -chdir=runtime fmt -recursive
terraform -chdir=runtime init
terraform -chdir=runtime validate
terraform -chdir=runtime plan
```

| Marco | Adições planejadas |
|---|---:|
| Network + IAM | 37 |
| Control Plane | 38 |
| Managed Node Group | 39 |
| Managed Add-ons | 43 |
| Pod Identity Associations | 48 |
| Outputs EKS | 48 |
| DynamoDB | 49 (esperado; validação sem erros relatada) |
| SQS | 50 |
| RDS + Secret Versions | 58 (confirmado) |
| ElastiCache | 61 (confirmado) |

Não executar `apply` até a autorização para provisionamento e revisão do plano/custos. `validate` e `plan` não comprovam inicialização de nodes, compatibilidade de add-ons, quotas, autenticação de workloads ou entrega de ponta a ponta. Não registrar planos binários ou states no Git.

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

Checkov encerrado na CI. Não refazer módulos. Revisar custos e quotas AWS, identidade administrativa, IP público atual /32, disponibilidade de tipos de instância e créditos. Primeiro aplicar somente o Bootstrap após confirmar uma adição (lifecycle), sem alterações/destruições; confirmar Persistent sem mudanças. Depois revisar novo plan Runtime (70 adições esperadas) e obter autorização explícita para apply. Não usar `-auto-approve`. Consulte [roteiro de provisionamento](DOCS/provisionamento.md). Após apply, validar cluster, nodes, add-ons, Pod Identity, RDS, Redis autenticado/TLS, SQS e DynamoDB. Instalar controllers, ESO, metrics-server, KEDA, ArgoCD; Helm/GitOps, schemas SQL, imagens SHA, deploy e testes ponta a ponta. CI app continua com pendências de gates, dependências e vulnerabilidades; não presumir imagens disponíveis. Sem DLQ, Terragrunt ou mudanças de código não autorizadas. Evidenciar falha e sucesso de gates, custo e vídeo conforme enunciado.
