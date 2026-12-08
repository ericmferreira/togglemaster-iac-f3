# ToggleMaster — Infraestrutura como Código | Fase 3

## Checkpoint prioritário — 08/12/2026 (antes do Argo CD)

Este registro prevalece sobre estados históricos anteriores. O runtime permanece destruído; não houve novo apply do runtime. O objetivo da próxima sessão é compreender e configurar o Argo CD, sem antecipar o provisionamento.

| Componente | Evidência / estado |
|---|---|
| Bootstrap | 6 recursos do primeiro ciclo, não alterados nesta sessão |
| Persistent | Apply confirmado: 2 added, 0 changed, 0 destroyed; 15 recursos esperados no total |
| Runtime | Plan confirmado: 70 to add, 0 to change, 0 to destroy; não aplicado |
| ECR | Cinco repositórios possuem a tag comum `ca23493e3c1e6e45fc96b27c4d7e5468a05cad64` |
| CI | Publicação observada; aprovação integral dos gates e CI do IaC após alteração ainda não comprovadas |
| Helm | Lint aprovado; templates de Secrets e Ingress renderizados; commit das imagens confirmado |
| ACM | Certificado público não exportável solicitado em us-east-2 para `togglemaster.ferr-ai.dev`; validação DNS informada pelo responsável |
| Argo CD | Ainda não configurado nem instalado |
| Homologação | Nenhum deployment da aplicação no EKS nesta sessão |

O commit de integração de Secrets e o push final do Ingress foram orientados, mas seus hashes/execução não foram apresentados. Conferir `git status`, `git log -5 --oneline` e CI em ambos os repositórios. O ARN ACM e a tag ECR não são credenciais.


**Atualização:** 03/12/2026 — CI IaC aprovada; primeiro ciclo apply/destroy concluído; Runtime desativado.

Este repositório contém a infraestrutura AWS utilizada na Fase 3 do Tech Challenge da Pós-Tech em DevOps & Cloud Architecture. A aplicação e os workflows de CI estão no repositório `togglemaster-app-f3`. A separação permite evoluir o código e a infraestrutura de forma independente.

## Arquitetura e ciclo de vida

| Camada | Finalidade | Situação |
|---|---|---|
| `bootstrap` | Bucket S3 do Terraform state | Provisionado |
| `persistent` | Cinco ECRs, OIDC/role de publicação e quatro Secrets | Provisionado e integração testada |
| `runtime` | Rede, IAM do cluster, EKS, bancos, cache e mensageria | Destruído (0 recursos no state); primeiro apply e destroy validados |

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

O cluster `togglemaster-eks` foi declarado com versão configurável (default informado durante implementação: `1.36`, suporte padrão confirmado pela CLI; criação confirmada), endpoints privado e público, acesso público restrito pelo CIDR configurado, autenticação `API`, bootstrap administrativo do criador e política de suporte STANDARD. Os add-ons padrão não são instalados automaticamente.

Managed Node Group em subnets privadas: AL2023 x86_64, `ON_DEMAND`, `m7i-flex.large`, disco de 30 GiB, min/desired 2, max 3. A escolha foi baseada na consulta de tipos elegíveis da conta e na necessidade de capacidade para cinco serviços e operadores. Elegibilidade não garante gratuidade ou disponibilidade. Não foi implementado autoscaler de nodes.

Managed add-ons declarados: `eks-pod-identity-agent`, `vpc-cni`, `kube-proxy` e `coredns`. O node group depende do agente e do CNI; CoreDNS e kube-proxy foram declarados após os nodes. A ordem funcionou e os oito pods de sistema ficaram Running sem restarts. Versões dos add-ons não fixadas explicitamente.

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

Os containers dos Secrets `togglemaster/database/{auth,flag,targeting}` foram provisionados em persistent (3 adicionados, 0 alterados/destruídos). Runtime recupera os ARNs via `data.terraform_remote_state.persistent`; provider Random `~> 3.7` e Terraform 1.17.2/AWS 6.72.0 conforme CLI relatada. O módulo RDS usa `ephemeral.random_password` (32 caracteres alfanuméricos), `aws_secretsmanager_secret_version.secret_string_wo`, leitura efêmera por `version_id` e `aws_db_instance.password_wo`. `credentials_version` controla alterações. Os argumentos write-only foram aceitos no apply após remoção de `manage_master_user_password = false`; autenticação e auditoria de state ainda pendentes. O Secret armazena username/password/dbname; endpoint sai em output não sensível. A composição de DATABASE_URL e ESO ainda não foi implementada. A versão corrente pode permanecer no Secret após destroy do runtime, mas a credencial não acessará o banco destruído; nova criação deverá gerar outra senha. Rotação não atômica, não automatizada; testar reaplicação, substituição e falhas parciais.

## Runtime — ElastiCache

Redis OSS 7.1, `cache.t4g.micro`, `default.redis7`, replication group `togglemaster-redis` com um único node, sem réplicas, failover ou Multi-AZ. Subnet group privado; SG de ingresso TCP 6379 a partir do SG EKS. Criptografia em repouso e TLS obrigatório (`rediss://`); AUTH Token configurado via credencial efêmera e write-only, ainda sem teste operacional. Retenção de snapshots 0. A aplicação usa Redis como cache recuperável. A versão 7.1 foi confirmada via CLI; a consulta de oferta de node falhou porque a operação indicada não existe. Provisionamento efetivo confirmado; autenticação ainda pendente. Outputs ID, ARN, endpoint primário, porta, URL TLS e SG/subnet group. Validar cliente e CA no deploy.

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

## Próxima sessão — Docker image sanitization (04/12/2026)

Trabalhar no repositório `togglemaster-app-f3` com o Runtime desligado. Prioridade: corrigir achados reais sem enfraquecer os gates existentes.

1. Recuperar os resultados existentes do Horusec, Trivy e Hadolint; executar localmente o Horusec por serviço e separar achados reais, falsos positivos e duplicações.
2. Revisar dependências Go (auth/evaluation), Python (flag/targeting/analytics) e Dockerfiles; corrigir versões e lockfiles/go.sum quando necessário, sem mudanças funcionais não autorizadas.
3. Construir e escanear cada imagem localmente, revisar SBOM, lint e testes disponíveis. Não tratar compileall como teste unitário. Não ignorar vulnerabilidades indiscriminadamente.
4. Validar a CI da aplicação e o bloqueio de publicação diante de vulnerabilidades críticas; conferir dependências entre jobs e reexecuções com tags imutáveis. Preservar OIDC, tags SHA e ECR.
5. Revisar `helm lint` e `helm template` localmente; reprovisionar apenas quando houver necessidade de integração. No próximo start, medir o apply completo, verificar 70 adições e plan sem mudanças, testar bancos/cache e Pod Identity antes da instalação dos controllers e GitOps.

Confirmar também commit/push e CI da correção RDS, pois a execução IaC #18 precede essa mudança. Nenhuma nova execução de scanner, Terraform ou auditoria do HEAD foi realizada nesta atualização documental.


## Alteração de Secrets e permissões — 08/12/2026

Foram adicionados somente dois containers de Secrets em `persistent/secrets-manager.tf`: `togglemaster/application/auth` e `togglemaster/application/evaluation`. Não há recursos de versão gerenciados para esses dois Secrets. Os valores operacionais serão cadastrados fora do Terraform. Mantida a chave AWS-managed e recovery_window_in_days=0 (exclusão sem recuperação). Outputs `application_secret_arns` e `application_secret_names` são mapas auth/evaluation; não expõem valores.

No runtime, `main.tf` consome os ARNs pelo remote state, `modules/iam/variables.tf` recebe map(string) e `modules/iam/main.tf` acrescenta values(var.application_secret_arns) ao concat de recursos da política ESO. As ações e associações Pod Identity permanecem iguais; escopo passa de quatro para seis ARNs exatos, sem wildcard novo. Não houve mudança de arquitetura.

Evidência: persistent plan 2/0/0 e apply 2/0/0; runtime plan 70/0/0 sem apply. CI após as alterações e permissões efetivas em execução ainda a confirmar. O plano do runtime foi exibido sem -out; gerar novo plano revisado antes do apply. ACM emitido manualmente fora do Terraform e CNAME Cloudflare também fora do state. Certificado público não exportável em us-east-2, domínio togglemaster.ferr-ai.dev. Preservar validação DNS e verificar validade a cada novo start; atualizar CNAME da aplicação após ALB ser criado. Não se deve incluir ACM nem DNS no destroy runtime.

