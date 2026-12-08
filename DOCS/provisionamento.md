# Roteiro de ciclo de vida — 03/12/2026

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

## Destroy do Runtime (procedimento reutilizável; primeiro teste concluído)

Executar na raiz do repositório. Confirmar contexto AWS e diretório. Nenhum controller ou aplicação foi instalado no primeiro ciclo; o pod de teste foi removido. O destroy elimina bancos, cache, tabela e fila e seus dados. Não executar destroy no Bootstrap ou Persistent.

```powershell
terraform -chdir=runtime plan -destroy -out=destroy.tfplan
```

Revisar o plano: esperado 70 destruições, nenhuma adição ou alteração, sujeito ao state real. Só então:

```powershell
$timer = [System.Diagnostics.Stopwatch]::StartNew()
terraform -chdir=runtime apply destroy.tfplan
$exitCode = $LASTEXITCODE
$timer.Stop()
Write-Host "Tempo total: $($timer.Elapsed.ToString('hh\:mm\:ss'))"
Write-Host "Exit Code: $exitCode"
```

Não versionar o plano. Não reutilizá-lo após alterações. Se falhar, preservar state e investigar. Após sucesso, conferir state list (data sources não são recursos gerenciados), ausência de recursos Runtime no console/CLI (EKS, nodes, RDS, Redis, NAT/EIP, EBS, VPC, SQS, DynamoDB, logs e IAM do Runtime) e persistent plan sem alterações. Roles service-linked e versões antigas dos Secrets podem permanecer; não excluir manualmente sem análise.

## Próximo start

Conferir créditos, identidade, IP público /32, quotas e tfvars. Garantir que a correção RDS esteja commitada e validada na CI.

```powershell
terraform -chdir=runtime init
terraform -chdir=runtime validate
terraform -chdir=runtime plan -out=tfplan
```

Se state vazio e plan 70 adições, revisar e aplicar com cronômetro como acima (`apply tfplan`). Atualizar kubeconfig e outputs, que podem mudar. Confirmar plan sem alterações. Validar nodes, pods, DNS interno e externo, HTTPS com cliente que valida certificado, autenticação RDS e Redis TLS (incluindo rejeição sem token), Pod Identity e permissões SQS/DynamoDB sem imprimir segredos. Depois controllers, ESO, Helm, ArgoCD, GitOps e testes end-to-end. Antes de destroys futuros, remover recursos externos criados pelos controllers, especialmente ALBs.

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


## Alteração de Secrets e permissões — 08/12/2026

Foram adicionados somente dois containers de Secrets em `persistent/secrets-manager.tf`: `togglemaster/application/auth` e `togglemaster/application/evaluation`. Não há recursos de versão gerenciados para esses dois Secrets. Os valores operacionais serão cadastrados fora do Terraform. Mantida a chave AWS-managed e recovery_window_in_days=0 (exclusão sem recuperação). Outputs `application_secret_arns` e `application_secret_names` são mapas auth/evaluation; não expõem valores.

No runtime, `main.tf` consome os ARNs pelo remote state, `modules/iam/variables.tf` recebe map(string) e `modules/iam/main.tf` acrescenta values(var.application_secret_arns) ao concat de recursos da política ESO. As ações e associações Pod Identity permanecem iguais; escopo passa de quatro para seis ARNs exatos, sem wildcard novo. Não houve mudança de arquitetura.

Evidência: persistent plan 2/0/0 e apply 2/0/0; runtime plan 70/0/0 sem apply. CI após as alterações e permissões efetivas em execução ainda a confirmar. O plano do runtime foi exibido sem -out; gerar novo plano revisado antes do apply. ACM emitido manualmente fora do Terraform e CNAME Cloudflare também fora do state. Certificado público não exportável em us-east-2, domínio togglemaster.ferr-ai.dev. Preservar validação DNS e verificar validade a cada novo start; atualizar CNAME da aplicação após ALB ser criado. Não se deve incluir ACM nem DNS no destroy runtime.

### Ponto de retomada

1. Conferir commits, push e CI dos dois repositórios, incluindo gates independentes e eventual atualização de imagens no GitOps; não afirmar CI/CD integral.
2. Aprender Argo CD e criar manifesto Application em `gitops/argocd`; confirmar URL real do repo, branch main, path gitops/charts e namespace togglemaster. Decidir sync manual inicial e estratégia de atualização dos values antes de habilitar automação.
3. Revisar versões/compatibilidade dos controllers (ESO v1, KEDA e Pod Identity, AWS LBC com rewrite, Metrics Server, Argo CD); revisar capacidade e IAM. Só então aprovar novo plan/apply runtime.
4. Atualizar kubeconfig, conferir nodes e dependências; preencher hosts obtidos dos outputs Terraform, cadastrar MASTER_KEY, instalar controllers/CRDs antes da aplicação. Validar acesso real a PostgreSQL, Redis TLS, SQS e DynamoDB.
5. Sincronizar de forma controlada; inicializar bancos conforme código original, iniciar Auth e gerar API Key válida, cadastrar no Secrets Manager e validar Evaluation. Evitar esperar saúde global antes de gerar chave necessária ao Evaluation.
6. Obter DNS do ALB, atualizar CNAME no Cloudflare, testar TLS e rotas dos cinco serviços, chamadas funcionais, HPA/KEDA e GitOps. Antes de destruir, remover Ingress e recursos externos dos controllers enquanto cluster está ativo e aguardar limpeza do ALB.

Não há garantia de funcionamento apenas por Helm lint/template. Os endpoints vazios, API Key dinâmica, instalação dos controllers e validação de integração são bloqueadores de deployment imediato.

