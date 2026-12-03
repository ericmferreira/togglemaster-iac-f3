# Checkpoint Checkov — 03/12/2026

Fonte: leitura direta dos quatro ZIPs SARIF enviados. Contagem de falhas sem `suppressions` e exceções com `suppressions`; não são CVEs nem severidades comprovadas.

| Execução | Registros | Falhas ativas | Exceções |
|---|---:|---:|---:|
| checkov-security-report.zip | 57 | 57 | 0 |
| checkov-security-report (1).zip | 54 | 54 | 0 |
| checkov-security-report (2).zip | 55 | 51 | 4 |
| checkov-security-report (3).zip | 55 | 48 | 7 |

## Falhas ativas por módulo

| Arquivo | Check | Ocorrências | Descrição original |
|---|---|---:|---|
| `bootstrap/main.tf` | `CKV2_AWS_61` | 1 | Ensure that an S3 bucket has a lifecycle configuration |
| `bootstrap/main.tf` | `CKV2_AWS_62` | 1 | Ensure S3 buckets should have event notifications enabled |
| `bootstrap/main.tf` | `CKV_AWS_144` | 1 | Ensure that S3 bucket has cross-region replication enabled |
| `bootstrap/main.tf` | `CKV_AWS_145` | 1 | Ensure that S3 buckets are encrypted with KMS by default |
| `bootstrap/main.tf` | `CKV_AWS_18` | 1 | Ensure the S3 bucket has access logging enabled |
| `persistent/main.tf` | `CKV_AWS_136` | 5 | Ensure that ECR repositories are encrypted using KMS |
| `persistent/secrets-manager.tf` | `CKV2_AWS_57` | 3 | Ensure Secrets Manager secrets should have automatic rotation enabled |
| `persistent/secrets-manager.tf` | `CKV_AWS_149` | 3 | Ensure that Secrets Manager secret is encrypted using KMS CMK |
| `runtime/modules/dynamodb/main.tf` | `CKV_AWS_119` | 1 | Ensure DynamoDB Tables are encrypted using a KMS Customer Managed CMK |
| `runtime/modules/dynamodb/main.tf` | `CKV_AWS_28` | 1 | Ensure DynamoDB point in time recovery (backup) is enabled |
| `runtime/modules/elasticache/main.tf` | `CKV2_AWS_50` | 1 | Ensure AWS ElastiCache Redis cluster with Multi-AZ Automatic Failover feature set to enabled |
| `runtime/modules/elasticache/main.tf` | `CKV_AWS_191` | 1 | Ensure ElastiCache replication group is encrypted by KMS using a customer managed Key (CMK) |
| `runtime/modules/elasticache/main.tf` | `CKV_AWS_31` | 1 | Ensure all data stored in the ElastiCache Replication Group is securely encrypted at transit and has auth token |
| `runtime/modules/rds/main.tf` | `CKV2_AWS_30` | 3 | Ensure Postgres RDS as aws_db_instance has Query Logging enabled |
| `runtime/modules/rds/main.tf` | `CKV2_AWS_60` | 3 | Ensure RDS instance with copy tags to snapshots is enabled |
| `runtime/modules/rds/main.tf` | `CKV_AWS_118` | 3 | Ensure that enhanced monitoring is enabled for Amazon RDS instances |
| `runtime/modules/rds/main.tf` | `CKV_AWS_129` | 3 | Ensure that respective logs of Amazon Relational Database Service (Amazon RDS) are enabled |
| `runtime/modules/rds/main.tf` | `CKV_AWS_133` | 3 | Ensure that RDS instances has backup policy |
| `runtime/modules/rds/main.tf` | `CKV_AWS_157` | 3 | Ensure that RDS instances have Multi-AZ enabled |
| `runtime/modules/rds/main.tf` | `CKV_AWS_161` | 3 | Ensure RDS database has IAM authentication enabled |
| `runtime/modules/rds/main.tf` | `CKV_AWS_293` | 3 | Ensure that AWS database instances have deletion protection enabled |
| `runtime/modules/rds/main.tf` | `CKV_AWS_353` | 3 | Ensure that RDS instances have performance insights enabled |

## Exceções reconhecidas

| Check | Arquivo | Justificativa registrada no SARIF |
|---|---|---|
| `CKV_AWS_158` | `runtime/modules/eks/logging.tf` | CloudWatch Logs provides default AES-256 encryption at rest. A dedicated KMS key is not required for this academic environment. |
| `CKV_AWS_338` | `runtime/modules/eks/logging.tf` | Seven-day log retention intentionally selected for the temporary academic environment. |
| `CKV_AWS_339` | `runtime/modules/eks/main.tf` | Kubernetes 1.36 is confirmed by the AWS EKS API to be under standard support until August 2027. |
| `CKV_AWS_39` | `runtime/modules/eks/main.tf` | Public endpoint required for remote administration and restricted to authorized IPv4 addresses. |
| `CKV_AWS_38` | `runtime/modules/eks/main.tf` | Terraform input validation restricts public endpoint access to valid IPv4 /32 CIDRs. |
| `CKV_AWS_58` | `runtime/modules/eks/main.tf` | EKS Kubernetes 1.28 and later provides default envelope encryption using an AWS-owned KMS key. |
| `CKV2_AWS_11` | `runtime/modules/network/main.tf` | VPC Flow Logs intentionally omitted for the temporary academic environment to limit logging costs. |

## Próxima decisão

RDS: 27 ocorrências (9 controles × 3 instâncias). Não aplicar exceções automaticamente. A ausência de backups, Multi-AZ, proteção contra exclusão e rotação foi discutida para o laboratório, mas os controles ainda são falhas ativas. Avaliar logs, tags de snapshots, monitoramento e riscos de usuários administrativos. ElastiCache AUTH ainda pendente; qualquer solução deve preservar a estratégia de credenciais e evitar exposição no state. S3 lifecycle exige cuidado para preservar versões recuperáveis do state. Os demais controles serão tratados posteriormente.

Network e EKS: zero falhas ativas no último SARIF, sete exceções ao todo. A redução de 57 para 48 falhas ativas combina quatro ocorrências iniciais removidas, sete exceções e dois novos controles do log group justificados; não equivale a nove vulnerabilidades corrigidas.
