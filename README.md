# ToggleMaster — Infraestrutura como Código | Fase 3

**Atualização:** 03/12/2026 — implementação declarativa completa; 61 adições confirmadas antes do hardening; 63 esperadas após Network/EKS. Runtime ainda não provisionado.

Este repositório contém a infraestrutura AWS utilizada na Fase 3 do Tech Challenge da Pós-Tech em DevOps & Cloud Architecture. A aplicação e os workflows de CI estão no repositório `togglemaster-app-f3`. A separação permite evoluir o código e a infraestrutura de forma independente.

## Arquitetura e ciclo de vida

| Camada | Finalidade | Situação |
|---|---|---|
| `bootstrap` | Bucket S3 do Terraform state | Provisionado |
| `persistent` | Cinco ECRs, OIDC/role de publicação e três Secrets | Provisionado e integração testada |
| `runtime` | Rede, IAM do cluster, EKS, bancos, cache e mensageria | Declarado; plan 63 esperado; sem apply |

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

Redis OSS 7.1, `cache.t4g.micro`, `default.redis7`, replication group `togglemaster-redis` com um único node, sem réplicas, failover ou Multi-AZ. Subnet group privado; SG de ingresso TCP 6379 a partir do SG EKS. Criptografia em repouso e TLS obrigatório (`rediss://`); sem token de autenticação adicional nesta etapa. Retenção de snapshots 0. A aplicação usa Redis como cache recuperável. A versão 7.1 foi confirmada via CLI; a consulta de oferta de node falhou porque a operação indicada não existe. Confirmar disponibilidade efetiva no provisionamento. Outputs ID, ARN, endpoint primário, porta, URL TLS e SG/subnet group. Validar cliente e CA no deploy.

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

## Qualidade e segurança

Checkov: 48 falhas ativas e 7 exceções reconhecidas no último SARIF. Consulte [relatório consolidado](DOCS/checkov-checkpoint.md). Terragrunt não é obrigatório e não será adotado.

## Ponto exato de retomada

**RDS PostgreSQL**, um módulo por vez. Network e EKS encerrados quanto às falhas ativas do Checkov, não quanto à operação na AWS. Confirmar `terraform -chdir=runtime fmt -recursive`, `validate` e `plan` (63 esperado) e situação dos commits Network/EKS antes de avançar. Não repetir correções já feitas. Analisar os nove controles RDS (27 ocorrências) do relatório atual; discutir cada mudança e exceção, sem criar recursos apenas para satisfazer scanner. Copy tags to snapshots é candidato simples; logs, monitoramento, backup e demais controles precisam decisão contextual. Depois ElastiCache (3), Bootstrap (5), Secrets Manager (6), ECR (5), DynamoDB (2). Não alterar tudo de uma vez. Não desabilitar gates globalmente. Manter `soft_fail: false` e exceções localizadas com justificativa em inglês.

Depois: nova CI, custos regionais consolidados e quotas; autorização explícita para apply do Runtime; validar EKS/nodes/add-ons/identidades, credenciais efêmeras e reaplicações, bancos/cache/SQS/DynamoDB; instalar controllers, ESO, metrics-server, KEDA, ArgoCD e Helm/GitOps; compor DATABASE_URL, inicializar SQL, verificar TLS Redis e autenticação; entregar imagens e testar fluxo ponta a ponta e destroy. Não pressupor imagens disponíveis no ECR. Corrigir enforcement da CI app e evidenciar falha e sucesso do gate exigidos pela Fase 3 antes da entrega. Sem Terragrunt, DLQ ou alterações de código de aplicação não autorizadas. Estimativa AWS, relatório PDF/txt, participantes, links e vídeo até 20 min ainda pendentes.

Para retomar em nova conversa, enviar este checkpoint, o relatório `DOCS/checkov-checkpoint.md` e os arquivos do módulo em análise (ou ZIP atualizado sem state/credenciais). Pedir: "Continuar ToggleMaster Fase 3 a partir do checkpoint; tratar apenas RDS, sem apply". Não é necessário reproduzir a conversa anterior. Não inventar hashes, resultados ou conteúdo de arquivos não inspecionados.
