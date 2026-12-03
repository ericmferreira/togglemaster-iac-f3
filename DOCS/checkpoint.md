# Checkpoint integrado — ToggleMaster Fase 3

**Data:** 03/12/2026 | **Ponto de retomada:** SQS | **Runtime:** sem apply.

## Instruções de retomada

Continuar de onde paramos, sem reconstruir CI, IAM, Network, EKS ou DynamoDB. Usar PowerShell, Terraform, módulos pequenos e Conventional Commits com escopos. Apresentar alterações por arquivo, explicar decisões, executar fmt/init quando necessário/validate/plan, confirmar resultado e somente então sugerir commit. Não alterar código da aplicação para corrigir problemas de desenvolvimento. Não provisionar runtime sem autorização explícita. Não afirmar que um plano válido equivale a um ambiente funcional.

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
| SQS | Próximo | Ainda sem implementação |
| RDS, Redis, secrets, controllers e CD | Pendentes | Não provisionados neste checkpoint |

Baseline: `Plan: 49 to add, 0 to change, 0 to destroy` (valor esperado; usuário confirmou ausência de erros, mas não colou a linha final do plan do DynamoDB). Commit sugerido `feat(dynamodb): implement analytics table with on-demand capacity`, ainda não confirmado explicitamente. Não repetir commit se já efetuado.

## CI: histórico consolidado

Repositório `togglemaster-app-f3`; cinco serviços: auth/evaluation (Go), flag/targeting/analytics (Python). Gitleaks global e matriz de cinco serviços com fail-fast false. Jobs independentes `lint-and-test`, `horusec`, `sca`, `container-build` (21 previstos). Python compileall não é teste unitário; Ruff reportou achados, Go apresentou problemas de dependências/go.sum. Horusec v2.8.0 falhou ao detectar Docker; v2.9.0-beta.3 com debug gerou cinco SARIFs. Hadolint threshold error; Buildx com cache GHA, load local e tags SHA. Trivy filesystem e image scans, relatórios antes dos gates HIGH/CRITICAL (incluindo unfixed), SBOM CycloneDX antes do gate de imagem, artefatos com retenção 30 dias. Code Scanning registrou 1.733 alertas inicialmente e 1.776 depois; são alertas, não CVEs únicas. O checkpoint anterior registrou 21 artefatos antes da inclusão de SCA; não extrapolar essa contagem para a execução final.

OIDC AWS e push para os cinco ECRs foram testados após flexibilizar temporariamente o gate de imagem; imagens removidas e exit-code 1 restaurado. Não repetir o teste nem introduzir bypass permanente. CI está funcional e considerada encerrada nesta etapa, com pendências: enforcement entre jobs independentes, reexecução com tags imutáveis, hardening de imagens, confirmação individual de relatórios, Dependency Graph opcional, proteção de branch e DAST após deployment. Não tratar uma execução vermelha por achados como falha de funcionamento do pipeline.

## IaC: estado e contratos

Repositório `togglemaster-iac-f3`, região `us-east-2`. Bucket `togglemaster-terraform-state-rm375819`; bootstrap local, persistent/runtime remotos com chaves `persistent/terraform.tfstate` e `runtime/terraform.tfstate`, criptografia e use_lockfile. Init e validate das três camadas bem-sucedidos na migração. Persistent state list mostrou 11 endereços (incluindo dois data sources); bootstrap um recurso. Runtime não tinha state antes do provisionamento. Não incluir state, backups ou tfvars privados no Git. ECRs imutáveis, scan on push, AES256; role `ToggleMaster-GitHubActions-ECR-Publisher`, OIDC restrito à main da aplicação, BatchGetImage incluído. Não confundir count de data sources com recursos criados.

Network: VPC 10.0.0.0/16; public_a 10.0.10.0/24, public_b 10.0.20.0/24, private_a 10.0.100.0/24, private_b 10.0.200.0/24; AZs us-east-2a/b; IGW, NAT único em public_a, EIP, tags ELB, DNS. Outputs públicos/privados adicionados. IAM roles cluster, nodes, CNI, ESO, ALBC, evaluation, analytics, KEDA. Policies de workloads usam nomes `analytics-queue` e `ToggleMasterAnalytics`; preservar nomes ou atualizar permissões de forma coordenada.

EKS: `togglemaster-eks`, versão default informada 1.36 (verificar oferta real antes do apply), support STANDARD, bootstrap_self_managed_addons=false, authentication_mode API, bootstrap creator admin, endpoints público restrito a CIDR e privado. Node group `${cluster_name}-workers`, AL2023_x86_64_STANDARD, ON_DEMAND, m7i-flex.large, disco 30 GiB, min/desired/max 2/2/3. Não instalar autoscaler de nodes agora. KEDA escala pods de analytics, não nodes. Add-ons: agente Pod Identity, VPC CNI com associação aws-node no próprio addon, CoreDNS e kube-proxy. Dependências declaradas: agente → CNI → nodes → CoreDNS/kube-proxy; confirmar que os add-ons anteriores aos nodes conseguem ficar ativos e não há bloqueio de bootstrap no apply. Se necessário, revisar ordem com documentação e logs, não assumir que a validação declarativa resolve readiness. Associações adicionais em `pod-identity.tf`: external-secrets/external-secrets, kube-system/aws-load-balancer-controller, togglemaster/evaluation-service, togglemaster/analytics-service, keda/keda-operator. Service Accounts ainda precisam ser configuradas nos charts. Outputs do root para cluster e nodes. Sem access entries extras; preferir principal administrativo não-root na criação/uso.

DynamoDB: módulo com main/variables/outputs/versions, `aws_dynamodb_table.main`, nome ToggleMasterAnalytics, hash event_id S, PAY_PER_REQUEST, PITR e deletion protection false, sem sort key/índices. README e app.py confirmam requisitos. `aws dynamodb list-tables --region us-east-2` retornou `TableNames: []`; não existe tabela legada. Outputs table_name/table_arn/table_id, expostos no runtime. Não criar no persistent. A aplicação usa PutItem, UUID como chave e delete_message só após sucesso. Não precisa declarar atributos não-chave. SDK boto3 1.43.114 informado no requirements, usa sessão padrão; confirmar credenciais de Pod Identity em execução, sem AWS keys estáticas.

## Próximo passo exato: SQS

Criar módulo `runtime/modules/sqs/` e integrar ao root. Nome `analytics-queue` (compatível com IAM existente). Fila Standard é proposta, ainda não decisão final de implementação. Analytics recebe até 10 mensagens, WaitTimeSeconds=20, processa em série, grava no DynamoDB e só então deleta. Em JSON inválido/ClientError, não deleta; mensagem pode reaparecer. Avaliar DLQ/redrive e maxReceiveCount, visibility timeout suficiente para lote, retenção, criptografia SSE-SQS e long polling; não inventar valores como se estivessem aprovados. Verificar código evaluation-service para requisitos do produtor se necessário. Não alterar aplicação. Expor URL, ARN e nome; URL será usada em AWS_SQS_URL. Confirmar compatibilidade com policies evaluation (SendMessage), analytics (ReceiveMessage/DeleteMessage), KEDA (GetQueueAttributes). Considerar idempotência como limitação da aplicação: UUID novo a cada reprocessamento pode duplicar eventos; não refatorar no escopo IaC.

## Pendências antes do apply e CD

- Confirmar quotas, oferta de versão EKS/add-ons e tipo EC2 nas AZs, custo de NAT/EC2/EKS/RDS/Redis/ALB; revisar plano e estratégia de limpeza.
- Implementar RDS (auth, flag, targeting), Redis (evaluation), Secrets Manager e regras de rede. Arquitetura stateless; sem PVC para dados dos serviços.
- Validar cluster, nodes, DNS, CNI, IAM/Pod Identity e conectividade; instalar controllers/operators, Helm e Argo CD. ALB previsto, KEDA apenas analytics. Validar ingressos e dependências conforme código.
- Resolver estratégia de publicação/entrega sem enfraquecer gates; nenhuma imagem do teste deve ser presumida disponível.
- Documentar evidências do apply e testes end-to-end, estimativas reais de custo e destroy; não remover persistent/bootstrap junto com runtime.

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

Mensagens registradas conforme conversa, não auditoria de git log. Não registrar hashes inventados.

## Base e limites deste checkpoint

Foram consultados README/checkpoint anteriores da aplicação, ZIP IaC anterior à implementação do EKS e arquivos README/app.py/requirements do analytics. Alterações posteriores ao ZIP foram reconstruídas pelas declarações e confirmações da conversa. Não houve inspeção do HEAD atual nem execução de Terraform neste ambiente. Atualizar este arquivo ao encerrar cada sessão.
