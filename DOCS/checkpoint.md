# Checkpoint integrado — ToggleMaster Fase 3

**Data:** 03/12/2026 | **Ponto de retomada:** CI do IaC (Checkov/TFLint) e revisão pré-apply | **Runtime:** sem apply.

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
| CI IaC | Próximo | Workflows vazios no ZIP |
| Controllers, Helm, GitOps, CD | Pendentes | Runtime sem apply |

Baseline confirmado: `Plan: 61 to add, 0 to change, 0 to destroy`. Persistent: 12 recursos gerenciados (mais dois data sources no histórico de state). Bootstrap: 1. Secrets commit confirmado; RDS e ElastiCache commits sugeridos, não inferir hashes nem repetir commits já realizados.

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

Redis OSS 7.1, `cache.t4g.micro`, `default.redis7`, replication group `togglemaster-redis` com um único node, sem réplicas, failover ou Multi-AZ. Subnet group privado; SG de ingresso TCP 6379 a partir do SG EKS. Criptografia em repouso e TLS obrigatório (`rediss://`); sem token de autenticação adicional nesta etapa. Retenção de snapshots 0. A aplicação usa Redis como cache recuperável. A versão 7.1 foi confirmada via CLI; a consulta de oferta de node falhou porque a operação indicada não existe. Confirmar disponibilidade efetiva no provisionamento. Outputs ID, ARN, endpoint primário, porta, URL TLS e SG/subnet group. Validar cliente e CA no deploy.

## Qualidade e segurança do IaC — próxima etapa

A CI deste repositório ainda não está implementada: `.github/workflows/` está vazio no ZIP revisado. A proposta é executar verificações em Pull Requests e pushes na main, sem credenciais AWS, sem backend remoto e sem apply/destroy:

| Verificação | Escopo |
|---|---|
| Terraform fmt | `terraform fmt -check -recursive` na raiz |
| Terraform validate | Matrix bootstrap/persistent/runtime; `terraform init -backend=false` e `terraform validate` |
| TFLint | Regras Terraform e plugin AWS; verificar roots e módulos locais |
| Checkov | Scan estático HCL das três camadas; relatório mesmo quando houver achados |
| Gitleaks | Detecção de segredos no repositório e histórico conforme configuração |

A implementação deverá fixar versões compatíveis das ferramentas, validar suporte aos blocos `ephemeral` e argumentos write-only, testar o comportamento dos gates e preservar relatórios sem divulgar state, plans ou credenciais. SARIF/Code Scanning dependerá da disponibilidade no repositório; artefatos são alternativa. Não desabilitar regras globalmente para obter uma execução verde. Classificar achados, corrigir bloqueadores e registrar exceções específicas, justificadas e aprovadas. O scan não comprova funcionamento na AWS. A CI não fará plan remoto, pois exigiria uma identidade AWS própria; o apply permanece manual e controlado.

Terragrunt não é exigido pelo enunciado da Fase 3. Não será introduzido neste momento: os três roots e os módulos Terraform atendem à organização atual sem uma camada adicional de orquestração. Checkov e TFLint são melhorias DevSecOps do IaC, não exigências literais adicionais ao enunciado.

Referências: [Checkov](https://github.com/bridgecrewio/checkov), [TFLint](https://github.com/terraform-linters/tflint), [Terraform validate](https://developer.hashicorp.com/terraform/cli/commands/validate), [Terragrunt](https://docs.terragrunt.com/getting-started/terminology/).

## Revisão estática pré-provisionamento — achados iniciais

A inspeção do ZIP atual confirmou os sete módulos instanciados e a arquitetura declarada. Não houve execução de Terraform, Checkov ou TFLint nesta revisão. Os pontos abaixo são observações do código, não resultados de scanners.

| Prioridade | Evidência no código | Ação pendente |
|---|---|---|
| Antes do apply | `runtime/modules/eks/addons.tf`: agente e CNI precedem os nodes | Conferir se a API/provider espera estado ACTIVE sem nodes; evitar bloqueio de bootstrap. Confirmar versão EKS 1.36, add-ons e oferta EC2. |
| Antes de instalar ESO | `runtime/modules/iam/main.tf`: policy external_secrets com `resources = ["*"]` | Restringir aos ARNs dos secrets necessários, preservando ações realmente usadas; conferir SDK e identidade. |
| Antes do deploy | `runtime/modules/rds/credentials.tf`: versões de secrets contêm username, password, dbname, mas não endpoint | Definir composição de DATABASE_URL com endpoint do RDS, TLS e sincronização pelo ESO; executar scripts SQL de inicialização. |
| Antes do apply | `runtime/modules/rds/main.tf` e `credentials.tf`: write-only e versão efêmera | Testar criação, reaplicação, falha parcial e substituição; alterações de senha não são atômicas. Não ler/exportar valor para state ou logs. |
| Antes do apply | `bootstrap/main.tf`: apenas recurso bucket, sem versionamento/bloqueio público explícitos | Verificar configuração efetiva AWS; avaliar hardening sem mudanças automáticas. Bootstrap state local é exceção ao requisito remoto, documentar e avaliar conformidade final. |
| Antes do deploy | `runtime/modules/elasticache/main.tf`: TLS obrigatório, sem autenticação adicional | Validar rediss://, certificado/CA e restrição de rede; avaliar risco de acesso por outros workloads. |
| Qualidade | `runtime/modules/eks/main.tf`: tag do node group `Environment = "Persistent"` | Corrigir para Runtime em commit separado; não altera ciclo de vida. |
| Qualidade | `runtime/modules/rds/verisons.tf`: nome digitado incorretamente; `runtime/modules/eks/backend.tf` vazio | Renomear para versions.tf e avaliar remoção do arquivo vazio; não são bloqueadores por si só. |
| Segurança dos artefatos | ZIP contém states/backups e runtime/terraform.tfvars, apesar do .gitignore | Não compartilhar nem versionar esses arquivos; conferir `git ls-files` e histórico sem expor conteúdo. |

Outros itens para revisão: logs/auditoria EKS, VPC Flow Logs, política de retenção ECR, proteção/backup de bancos e PITR, ausência de DLQ (decisão de escopo), isolamento entre workloads e custo/quotas. Não adicionar recursos ou suprimir checks sem justificar e discutir. Confirmar orçamento AWS atualizado e preço regional antes do apply; não há estimativa consolidada validada neste checkpoint.

## Próximo passo exato

Implementar workflow de CI IaC e configuração TFLint, começando por fmt/init sem backend/validate, lint e Checkov. Definir Gitleaks e formato de relatórios; confirmar versões e gates. Rodar CI, revisar achados e somente depois planejar apply completo autorizado. Não instalar Terragrunt. Não realizar refatorações ou adicionar infraestrutura por conta própria. Após apply validar AWS/Kubernetes, inicializar schemas, instalar controllers e GitOps, comprovar entrega, custos e destroy. Nenhuma imagem de teste ECR deve ser presumida disponível.

## Histórico de commits / marcos

| Marco | Mensagem proposta ou confirmada no fluxo |
|---|---|
| Network outputs | `feat(network): expose public and private subnet IDs` |
| Control plane | `feat(eks): implement Kubernetes control plane` |
| Nodes | `feat(eks): implement managed node group` |
| Add-ons | `feat(eks): implement managed addons and pod identity agent` |
| Identidades | `feat(eks): implement pod identity associations` |
| Outputs | `feat(eks): expose cluster and node group outputs` |
| DynamoDB | `feat(dynamodb): implement analytics table with on-demand capacity` |
| SQS | `feat(sqs): implement analytics standard queue` |
| Secrets | `feat(secrets): provision persistent database secrets` (confirmado) |
| RDS | `feat(rds): implement PostgreSQL instances with ephemeral credentials` |
| ElastiCache | `feat(elasticache): implement Redis cache for evaluation service` |

Mensagens registradas conforme conversa, não auditoria de git log. Não registrar hashes inventados.

## Base e limites deste checkpoint

Base atual: ZIP `togglemaster-iac-f3(2).zip` (código e documentação existentes), enunciado Fase 3 e resultados de CLI/plan/apply relatados na conversa. O histórico de CI da aplicação foi preservado dos documentos anteriores; não houve auditoria do HEAD do repositório de aplicação. Não houve execução de Terraform ou scanners nesta revisão. Nenhum arquivo Terraform foi alterado.
