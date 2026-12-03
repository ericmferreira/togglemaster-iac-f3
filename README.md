# ToggleMaster — Infraestrutura como Código | Fase 3

**Atualização:** 03/12/2026 — implementação declarativa completa; 61 adições no plan. Runtime ainda não provisionado.

Este repositório contém a infraestrutura AWS utilizada na Fase 3 do Tech Challenge da Pós-Tech em DevOps & Cloud Architecture. A aplicação e os workflows de CI estão no repositório `togglemaster-app-f3`. A separação permite evoluir o código e a infraestrutura de forma independente.

## Arquitetura e ciclo de vida

| Camada | Finalidade | Situação |
|---|---|---|
| `bootstrap` | Bucket S3 do Terraform state | Provisionado |
| `persistent` | Cinco ECRs, OIDC/role de publicação e três Secrets | Provisionado e integração testada |
| `runtime` | Rede, IAM do cluster, EKS, bancos, cache e mensageria | Declarado; plan 61; sem apply |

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

Os backends remotos utilizam `encrypt = true` e `use_lockfile = true`. Não há tabela DynamoDB para locking. O `.gitignore` exclui states, backups, planos, `.terraform` e arquivos de variáveis com valores locais; os lockfiles de providers devem permanecer versionados. Não publicar credenciais ou state. Versionamento do bucket é uma melhoria a avaliar, não uma configuração confirmada.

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

O cluster `togglemaster-eks` foi declarado com versão configurável (default informado durante implementação: `1.36`, disponibilidade a confirmar no apply), endpoints privado e público, acesso público restrito pelo CIDR configurado, autenticação `API`, bootstrap administrativo do criador e política de suporte STANDARD. Os add-ons padrão não são instalados automaticamente.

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

Tabela `ToggleMasterAnalytics`, chave `event_id` do tipo `S`, sem sort key ou índices secundários. O esquema foi confirmado no README e no `app.py` do analytics-service. Billing `PAY_PER_REQUEST`, criptografia padrão AWS, PITR e deletion protection desabilitados para o laboratório descartável. A tabela anterior não existe (`list-tables` retornou lista vazia). Nenhuma importação será necessária. A aplicação usa `AWS_DYNAMODB_TABLE`, `AWS_REGION` e `AWS_SQS_URL`, com cadeia padrão de credenciais boto3. O IAM restringe `PutItem` ao ARN da tabela com nome exato; mudanças no nome exigem revisão da policy.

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

## Próximas etapas

1. Implementar CI do IaC e revisar achados, sem ampliar o escopo sem aprovação.
2. Confirmar dependências, disponibilidade e custos antes do primeiro apply completo do runtime.
3. Validar infraestrutura e credenciais; instalar controllers, Helm, ESO, KEDA, Argo CD e GitOps.
4. Inicializar schemas, validar entrega e testes de ponta a ponta; registrar evidências e destroy.
5. Revisar enforcement da CI da aplicação e concluir relatório e vídeo da Fase 3.

O objetivo é uma arquitetura stateless no Kubernetes, sem PVCs para os dados dos serviços. A infraestrutura de dados é gerenciada pela AWS. O ALB é a solução de ingresso prevista, não provisionada neste checkpoint.

Consultar [checkpoint](DOCS/checkpoint.md) para retomar a implementação e [documentação acadêmica em elaboração](DOCS/documentacao-fase3.md) para a narrativa do trabalho. Commits seguem Conventional Commits com escopos.
