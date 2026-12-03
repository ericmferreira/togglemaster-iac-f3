# ToggleMaster — Infraestrutura como Código | Fase 3

**Atualização:** 03/12/2026 — implementação declarativa até DynamoDB. Runtime ainda não provisionado.

Este repositório contém a infraestrutura AWS utilizada na Fase 3 do Tech Challenge da Pós-Tech em DevOps & Cloud Architecture. A aplicação e os workflows de CI estão no repositório `togglemaster-app-f3`. A separação permite evoluir o código e a infraestrutura de forma independente.

## Arquitetura e ciclo de vida

| Camada | Finalidade | Situação |
|---|---|---|
| `bootstrap` | Bucket S3 do Terraform state | Provisionado |
| `persistent` | Cinco ECRs, provedor OIDC e role de publicação do GitHub Actions | Provisionado e integração testada |
| `runtime` | Rede, IAM do cluster, EKS, bancos, cache e mensageria | Parcialmente declarado; sem apply |

```text
bootstrap/
persistent/
runtime/
├── modules/
│   ├── network/
│   ├── iam/
│   ├── eks/
│   ├── dynamodb/
│   ├── sqs/          # pendente
│   ├── rds/          # pendente
│   └── elasticache/  # pendente
├── backend.tf
├── main.tf
├── variables.tf
└── outputs.tf
docs/
├── checkpoint.md
└── documentacao-fase3.md
```

A futura organização de Helm, GitOps e Secrets Manager será registrada quando implementada. Não se deve inferir que os diretórios pendentes já contêm recursos funcionais.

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

Não executar `apply` até a autorização para provisionamento e revisão do plano/custos. `validate` e `plan` não comprovam inicialização de nodes, compatibilidade de add-ons, quotas, autenticação de workloads ou entrega de ponta a ponta. Não registrar planos binários ou states no Git.

## Próximas etapas

1. SQS `analytics-queue` (Standard; avaliar DLQ, retenção e visibility timeout).
2. RDS PostgreSQL para auth, flag e targeting; ElastiCache Redis para evaluation.
3. Secrets Manager e integração com External Secrets.
4. Provisionamento controlado do runtime e validações AWS/Kubernetes.
5. Helm, controllers, Argo CD, GitOps, KEDA para analytics e validação de entrega.
6. Revisão dos gates de CI, tags imutáveis, segurança e evidências finais conforme prioridades do projeto.

O objetivo é uma arquitetura stateless no Kubernetes, sem PVCs para os dados dos serviços. A infraestrutura de dados é gerenciada pela AWS. O ALB é a solução de ingresso prevista, não provisionada neste checkpoint.

Consultar [checkpoint](docs/checkpoint.md) para retomar a implementação e [documentação acadêmica em elaboração](docs/documentacao-fase3.md) para a narrativa do trabalho. Commits seguem Conventional Commits com escopos.
