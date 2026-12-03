# Checkpoint Checkov — conclusão 03/12/2026

Sete SARIFs lidos diretamente; falhas ativas são registros sem suppressions. Não são contagens de CVEs.

| Artefato | Registros | Falhas ativas | Exceções |
|---|---:|---:|---:|
| checkov-security-report.zip | 57 | 57 | 0 |
| checkov-security-report (1).zip | 54 | 54 | 0 |
| checkov-security-report (2).zip | 55 | 51 | 4 |
| checkov-security-report (3).zip | 55 | 48 | 7 |
| checkov-security-report (4).zip | 51 | 21 | 30 |
| checkov-security-report (5).zip | 53 | 21 | 32 |
| checkov-security-report (6).zip | 52 | 6 | 46 |
| CI #18 (screenshot, sem SARIF final) | Não confirmado | 0 bloqueantes | Não confirmado |

## Último SARIF inspecionado — controles e exceções

| Controle | Ativas | Exceções |
|---|---:|---:|
| `CKV2_AWS_11` | 0 | 1 |
| `CKV2_AWS_30` | 0 | 3 |
| `CKV2_AWS_50` | 0 | 1 |
| `CKV2_AWS_57` | 0 | 4 |
| `CKV2_AWS_62` | 0 | 1 |
| `CKV_AWS_118` | 0 | 3 |
| `CKV_AWS_119` | 0 | 1 |
| `CKV_AWS_133` | 0 | 3 |
| `CKV_AWS_136` | 5 | 0 |
| `CKV_AWS_144` | 0 | 1 |
| `CKV_AWS_145` | 1 | 0 |
| `CKV_AWS_149` | 0 | 4 |
| `CKV_AWS_157` | 0 | 3 |
| `CKV_AWS_158` | 0 | 2 |
| `CKV_AWS_161` | 0 | 3 |
| `CKV_AWS_18` | 0 | 1 |
| `CKV_AWS_191` | 0 | 1 |
| `CKV_AWS_28` | 0 | 1 |
| `CKV_AWS_293` | 0 | 3 |
| `CKV_AWS_31` | 0 | 1 |
| `CKV_AWS_338` | 0 | 2 |
| `CKV_AWS_339` | 0 | 1 |
| `CKV_AWS_353` | 0 | 3 |
| `CKV_AWS_38` | 0 | 1 |
| `CKV_AWS_39` | 0 | 1 |
| `CKV_AWS_58` | 0 | 1 |

## Encerramento

As seis falhas finais eram CKV_AWS_136 (cinco ECR) e CKV_AWS_145 (um S3). A exceção do S3 foi movida ao recurso bucket; no ECR o usuário informou que só mudou uma quebra de linha. Não há comprovação da causa específica. CI #18, commit c83a7fb, seis jobs aprovados, 37s, dois artefatos. Não foi lido o SARIF final: não afirmar quantidade exata de exceções final. Exceções locais mantêm o gate bloqueante; não equivalem a correções efetivas. O AUTH Token write-only foi implementado, validado no plan e provisionado; teste de autenticação ainda pendente. Ver [checkpoint integrado](checkpoint.md) para decisões e riscos residuais.

![CI #18](evidencias/iac-ci-18.webp)

## Pós-provisionamento

Runtime provisionado em duas execuções. Remoção de `manage_master_user_password = false` corrigiu conflito RDS com `password_wo`. Revalidar CI após esse ajuste; não reabrir exceções já tratadas sem novo achado. Autenticação RDS/Redis pendente.

## Fechamento do ciclo

Destroy de 70 recursos concluído em 8min53s, exit code 0. State Runtime vazio e Persistent sem alterações. A aprovação IaC #18 permanece a última evidência de CI apresentada; revalidar a correção RDS na CI. A próxima etapa é sanitização das imagens da aplicação, não reabertura indiscriminada dos controles IaC.
