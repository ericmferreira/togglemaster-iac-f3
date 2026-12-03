# Checkpoint integrado — ToggleMaster Fase 3

**Data:** 03/12/2026 | **Ponto de retomada:** pré-provisionamento e apply controlado | **Runtime:** sem apply.

## Instruções de retomada

Continuar de onde paramos, sem reconstruir CI da aplicação ou os sete módulos IaC. Usar PowerShell, Terraform, módulos pequenos e Conventional Commits com escopos. Apresentar alterações por arquivo, explicar decisões, executar fmt/init quando necessário/validate/plan, confirmar resultado e somente então sugerir commit. Não alterar código da aplicação para corrigir problemas de desenvolvimento. Não provisionar runtime sem autorização explícita. Não afirmar que um plano válido equivale a um ambiente funcional.

## Estado atual e evidências

| Etapa | Situação | Evidência |
|---|---|---|
| Separação app/IaC | Concluída | Migração e commit relatados |
| CI | Funcional, não aprovada em todos os gates | Build, SARIF, SBOM e ECR testados |
| Bootstrap S3 | Provisionado | State local com bucket |
| Persistent ECR/OIDC | Provisionado | State remoto; push 5/5 testado |
| Network + IAM | Declarado | Plan 37 adições |
| EKS Control Plane | Declarado | Plan 38 |
| EKS Node Group | Declarado | Plan 39, commit confirmado |
| EKS Managed Add-ons | Declarado | Plan 43 confirmado |
| EKS Pod Identity | Declarado | Validação relatada; esperado 48 |
| EKS root outputs | Declarado | Commit confirmado; sem novos recursos |
| DynamoDB | Declarado | Validação sem erros relatada; esperado 49 |
| SQS | Declarado | Plan 50; sem DLQ |
| Secrets Manager persistent | Provisionado e commitado | Apply 3 added, 0 changed, 0 destroyed; list-secrets confirmado |
| RDS + Secret Versions | Declarado | Plan 58 confirmado |
| ElastiCache | Declarado | Plan 61 confirmado |
| CI IaC | Implementada | Execução #18: seis jobs aprovados |
| Controllers, Helm, GitOps, CD | Pendentes | Runtime sem apply |

Baseline histórico anterior ao hardening: `Plan: 61 to add, 0 to change, 0 to destroy`. Persistent tinha 12 recursos gerenciados nesse marco (mais dois data sources); agora possui 13. Bootstrap: 5 após hardening (1 no marco inicial). Secrets commit confirmado; RDS e ElastiCache commits sugeridos, não inferir hashes nem repetir commits já realizados.

## CI: histórico consolidado

Repositório `togglemaster-app-f3`; cinco serviços: auth/evaluation (Go), flag/targeting/analytics (Python). Gitleaks global e matriz de cinco serviços com fail-fast false. Jobs independentes `lint-and-test`, `horusec`, `sca`, `container-build` (21 previstos). Python compileall não é teste unitário; Ruff reportou achados, Go apresentou problemas de dependências/go.sum. Horusec v2.8.0 falhou ao detectar Docker; v2.9.0-beta.3 com debug gerou cinco SARIFs. Hadolint threshold error; Buildx com cache GHA, load local e tags SHA. Trivy filesystem e image scans, relatórios antes dos gates HIGH/CRITICAL (incluindo unfixed), SBOM CycloneDX antes do gate de imagem, artefatos com retenção 30 dias. Code Scanning registrou 1.733 alertas inicialmente e 1.776 depois; são alertas, não CVEs únicas. O checkpoint anterior registrou 21 artefatos antes da inclusão de SCA; não extrapolar essa contagem para a execução final.

OIDC AWS e push para os cinco ECRs foram testados após flexibilizar temporariamente o gate de imagem; imagens removidas e exit-code 1 restaurado. Não repetir o teste nem introduzir bypass permanente. CI está funcional e considerada encerrada nesta etapa, com pendências: enforcement entre jobs independentes, reexecução com tags imutáveis, hardening de imagens, confirmação individual de relatórios, Dependency Graph opcional, proteção de branch e DAST após deployment. Não tratar uma execução vermelha por achados como falha de funcionamento do pipeline.

## IaC: estado e contratos

Repositório `togglemaster-iac-f3`, região `us-east-2`. Bucket `togglemaster-terraform-state-rm375819`; bootstrap local, persistent/runtime remotos com chaves `persistent/terraform.tfstate` e `runtime/terraform.tfstate`, criptografia e use_lockfile. Init e validate das três camadas bem-sucedidos na migração. Persistent state list mostrou 11 endereços (incluindo dois data sources); bootstrap um recurso. Runtime não tinha state antes do provisionamento. Não incluir state, backups ou tfvars privados no Git. ECRs imutáveis, scan on push, AES256; role `ToggleMaster-GitHubActions-ECR-Publisher`, OIDC restrito à main da aplicação, BatchGetImage incluído. Não confundir count de data sources com recursos criados.

Network: VPC 10.0.0.0/16; public_a 10.0.10.0/24, public_b 10.0.20.0/24, private_a 10.0.100.0/24, private_b 10.0.200.0/24; AZs us-east-2a/b; IGW, NAT único em public_a, EIP, tags ELB, DNS. Outputs públicos/privados adicionados. IAM roles cluster, nodes, CNI, ESO, ALBC, evaluation, analytics, KEDA. Policies de workloads usam nomes `analytics-queue` e `ToggleMasterAnalytics`; preservar nomes ou atualizar permissões de forma coordenada.

EKS: `togglemaster-eks`, versão default informada 1.36 (verificar oferta real antes do apply), support STANDARD, bootstrap_self_managed_addons=false, authentication_mode API, bootstrap creator admin, endpoints público restrito a CIDR e privado. Node group `${cluster_name}-workers`, AL2023_x86_64_STANDARD, ON_DEMAND, m7i-flex.large, disco 30 GiB, min/desired/max 2/2/3. Não instalar autoscaler de nodes agora. KEDA escala pods de analytics, não nodes. Add-ons: agente Pod Identity, VPC CNI com associação aws-node no próprio addon, CoreDNS e kube-proxy. Dependências declaradas: agente → CNI → nodes → CoreDNS/kube-proxy; confirmar que os add-ons anteriores aos nodes conseguem ficar ativos e não há bloqueio de bootstrap no apply. Se necessário, revisar ordem com documentação e logs, não assumir que a validação declarativa resolve readiness. Associações adicionais em `pod-identity.tf`: external-secrets/external-secrets, kube-system/aws-load-balancer-controller, togglemaster/evaluation-service, togglemaster/analytics-service, keda/keda-operator. Service Accounts ainda precisam ser configuradas nos charts. Outputs do root para cluster e nodes. Sem access entries extras; preferir principal administrativo não-root na criação/uso.

DynamoDB: módulo com main/variables/outputs/versions, `aws_dynamodb_table.main`, nome ToggleMasterAnalytics, hash event_id S, PAY_PER_REQUEST, PITR e deletion protection false, sem sort key/índices. README e app.py confirmam requisitos. `aws dynamodb list-tables --region us-east-2` retornou `TableNames: []`; não existe tabela legada. Outputs table_name/table_arn/table_id, expostos no runtime. Não criar no persistent. A aplicação usa PutItem, UUID como chave e delete_message só após sucesso. Não precisa declarar atributos não-chave. SDK boto3 1.43.114 informado no requirements, usa sessão padrão; confirmar credenciais de Pod Identity em execução, sem AWS keys estáticas.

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

Checkov encerrado na CI. Não refazer módulos. Revisar custos e quotas AWS, identidade administrativa, IP público atual /32, disponibilidade de tipos de instância e créditos. Primeiro aplicar somente o Bootstrap após confirmar uma adição (lifecycle), sem alterações/destruições; confirmar Persistent sem mudanças. Depois revisar novo plan Runtime (70 adições esperadas) e obter autorização explícita para apply. Não usar `-auto-approve`. Consulte [roteiro de provisionamento](provisionamento.md). Após apply, validar cluster, nodes, add-ons, Pod Identity, RDS, Redis autenticado/TLS, SQS e DynamoDB. Instalar controllers, ESO, metrics-server, KEDA, ArgoCD; Helm/GitOps, schemas SQL, imagens SHA, deploy e testes ponta a ponta. CI app continua com pendências de gates, dependências e vulnerabilidades; não presumir imagens disponíveis. Sem DLQ, Terragrunt ou mudanças de código não autorizadas. Evidenciar falha e sucesso de gates, custo e vídeo conforme enunciado.
