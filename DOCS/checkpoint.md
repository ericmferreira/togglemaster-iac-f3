# Checkpoint integrado — ToggleMaster Fase 3

**Data:** 03/12/2026 | **Ponto de retomada:** Checkov — RDS, após Network e EKS | **Runtime:** sem apply.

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
| CI IaC | Implementada | Cinco jobs não Checkov aprovados; SARIF disponível |
| Controllers, Helm, GitOps, CD | Pendentes | Runtime sem apply |

Baseline histórico confirmado: `Plan: 61 to add, 0 to change, 0 to destroy`. Persistent: 12 recursos gerenciados (mais dois data sources no histórico de state). Bootstrap: 5 após hardening (1 no marco inicial). Secrets commit confirmado; RDS e ElastiCache commits sugeridos, não inferir hashes nem repetir commits já realizados.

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


## Situação consolidada — 03/12/2026

- Bootstrap: 5 recursos gerenciados, provisionados e validados na AWS; bucket preservado. Block Public Access e SSE-S3 AES256 importados; versionamento Enabled e policy DenyInsecureTransport aplicados (2 added, 0 changed, 0 destroyed). PolicyStatus.IsPublic=false. Backup local preservado fora do Git; state remoto versionado a partir da habilitação. Não destruir Bootstrap enquanto houver dependentes.
- Persistent: 12 recursos gerenciados, incluindo três Secrets sem credenciais iniciais; ECR e OIDC preservados. Runtime não foi aplicado.
- Runtime: último plan explicitamente confirmado antes das mudanças Network/EKS: 61 adições. Após adoção do default SG e criação do log group, baseline esperado 63 adições, zero alterações/destruições; confirmar novo plan (não inferir confirmação).
- IAM: ESO restrito aos três ARNs do Persistent via remote state; policies SQS/DynamoDB recebem outputs dos módulos (sem ARNs fixos); alterações validadas com plan 61 e commits confirmados. Sem novas roles. Tags do node group herdadas do provider Runtime; `verisons.tf` renomeado e backend vazio do EKS removido; usuário confirmou correções e commit.
- Network: `map_public_ip_on_launch = false` em todas as subnets; públicas continuam públicas pelas rotas; NAT usa EIP. `aws_default_security_group.main` com ingress/egress vazios. VPC Flow Logs omitidos com exceção CKV2_AWS_11 para laboratório temporário. SARIF confirma ausência de falhas ativas Network.
- EKS: logs api, audit, authenticator, controllerManager, scheduler; `logging.tf` cria `/aws/eks/${var.cluster_name}/cluster` com retenção 7 dias e dependência explícita do cluster. Validação IPv4 /32 não vazia via `try(cidrnetmask(cidr) == "255.255.255.255", false)`. Endpoint público restrito e privado habilitado. Versão 1.36 em STANDARD_SUPPORT confirmada pela CLI (até agosto de 2027; patch 1.36.5). Defaults dos add-ons confirmados: vpc-cni v1.22.4-eksbuild.14, coredns v1.14.7-eksbuild.35, kube-proxy v1.36.0-eksbuild.65, agent v1.4.1-eksbuild.3. Não fixados no código. Ordem agente/CNI antes dos nodes, CoreDNS/kube-proxy depois, ainda depende de teste real.
- CI IaC: `.github/workflows/iac-ci.yml`, `.tflint.hcl`; push/PR main e workflow_dispatch; seis jobs independentes: Terraform matrix bootstrap/persistent/runtime (fmt, init -backend=false -input=false -lockfile=readonly, validate), TFLint, Checkov e Gitleaks. Sem credenciais AWS ou apply. Repository Variables TERRAFORM_VERSION=1.17.2 e TFLINT_VERSION=v0.64.0 (valores definidos no fluxo; conferir configurações efetivas se necessário). TF_IN_AUTOMATION removido. Plugin AWS 0.50.0; Terraform preset recommended. Checkov bloqueante, CLI + SARIF `checkov-results.sarif`, artefato 30 dias; upload-sarif@v4 proposto para Code Scanning com security-events: write no job. Não confundir artefato confirmado com ingestão no dashboard, ainda não verificada. Repositório acadêmico pode ser público por decisão do usuário; verificar histórico do ZIP antes de expor dados sensíveis.
- CI: corrigidos warnings de version constraints (roots Terraform >=1.17.2, AWS 6.72.0; filhos mínimos >=6.72.0; RDS também Random >=3.7.0), Random indevidamente copiado para Bootstrap/Persistent removido, lock files atualizados para Windows/Linux; Random ~>3.7 exclusivamente Runtime. Exceção localizada TFLint para default.redis7 no root runtime, sem criar parameter group. fmt executado novamente após comentário. Usuário confirmou sucesso dos cinco jobs não Checkov; último SARIF confirma scanner funcional e falhas ativas restantes.
- Segurança de repositório: ZIP excluído localmente; remoção do histórico e inspeção de conteúdo sensível não comprovadas. Não tornar pública informação sensível; se exposição de credenciais for confirmada, revogar/rotacionar e tratar histórico. Não incluir arquivos state/tfvars/plan/backups/ZIP no Git. Gitleaks verde não prova ausência de dados sensíveis em ZIPs históricos.
- Commits Network/EKS: usuário deseja um commit por módulo; não presumir commits finais efetuados. Conferir `git status` e `git log` antes de registrar novos commits.

## Ponto exato de retomada

**RDS PostgreSQL**, um módulo por vez. Network e EKS encerrados quanto às falhas ativas do Checkov, não quanto à operação na AWS. Confirmar `terraform -chdir=runtime fmt -recursive`, `validate` e `plan` (63 esperado) e situação dos commits Network/EKS antes de avançar. Não repetir correções já feitas. Analisar os nove controles RDS (27 ocorrências) do relatório atual; discutir cada mudança e exceção, sem criar recursos apenas para satisfazer scanner. Copy tags to snapshots é candidato simples; logs, monitoramento, backup e demais controles precisam decisão contextual. Depois ElastiCache (3), Bootstrap (5), Secrets Manager (6), ECR (5), DynamoDB (2). Não alterar tudo de uma vez. Não desabilitar gates globalmente. Manter `soft_fail: false` e exceções localizadas com justificativa em inglês.

Depois: nova CI, custos regionais consolidados e quotas; autorização explícita para apply do Runtime; validar EKS/nodes/add-ons/identidades, credenciais efêmeras e reaplicações, bancos/cache/SQS/DynamoDB; instalar controllers, ESO, metrics-server, KEDA, ArgoCD e Helm/GitOps; compor DATABASE_URL, inicializar SQL, verificar TLS Redis e autenticação; entregar imagens e testar fluxo ponta a ponta e destroy. Não pressupor imagens disponíveis no ECR. Corrigir enforcement da CI app e evidenciar falha e sucesso do gate exigidos pela Fase 3 antes da entrega. Sem Terragrunt, DLQ ou alterações de código de aplicação não autorizadas. Estimativa AWS, relatório PDF/txt, participantes, links e vídeo até 20 min ainda pendentes.

Para retomar em nova conversa, enviar este checkpoint, o relatório `DOCS/checkov-checkpoint.md` e os arquivos do módulo em análise (ou ZIP atualizado sem state/credenciais). Pedir: "Continuar ToggleMaster Fase 3 a partir do checkpoint; tratar apenas RDS, sem apply". Não é necessário reproduzir a conversa anterior. Não inventar hashes, resultados ou conteúdo de arquivos não inspecionados.

## Evidência e limites

Histórico anterior preservado; ZIP do IaC é anterior às últimas alterações. Atualizações posteriores são baseadas nos retornos da conversa e quatro SARIFs lidos diretamente; não houve auditoria do HEAD nem execução do Terraform neste atendimento.
