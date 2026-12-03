# Roteiro de primeiro provisionamento — 03/12/2026

CI IaC #18 aprovada. Nenhum apply do Runtime confirmado. Executar na raiz do IaC com PowerShell, por etapas, sem auto-approve.

## 1. Pré-requisitos

Revisar estimativa regional e saldo de créditos, quotas EKS/EC2/RDS/ElastiCache/EIP/NAT, identidade IAM administrativa (evitar root), IP público atual /32, tfvars locais, acesso ao bucket e state. Considerar EKS, dois m7i-flex.large, NAT/EIP, três db.t4g.micro com 20 GiB gp3 cada, cache.t4g.micro, logs, quatro Secrets, ECR, S3, SQS, DynamoDB e futuro ALB. Preços não foram consultados nesta revisão. Confirmar disponibilidade e orçamento antes de criar recursos cobrados por hora.

```powershell
git status
aws sts get-caller-identity
terraform -chdir=bootstrap plan
```

Esperado: 1 add (lifecycle), 0 change, 0 destroy. Se divergir, investigar. Preservar backup seguro do state local. Após aprovação:

```powershell
terraform -chdir=bootstrap apply
aws s3api get-bucket-lifecycle-configuration --bucket togglemaster-terraform-state-rm375819 --region us-east-2
terraform -chdir=persistent plan
```

Persistent esperado: No changes. Não reaplicar sem necessidade.

## 2. Runtime

```powershell
terraform -chdir=runtime init
terraform -chdir=runtime validate
terraform -chdir=runtime plan
```

Esperado: 70 add, 0 change, 0 destroy. Conferir detalhes e custos; não compartilhar state nem credenciais. Após autorização explícita:

```powershell
terraform -chdir=runtime apply
```

Revisar o plan exibido pelo apply antes de confirmar. Se houver falha parcial, preservar state e diagnosticar; não destruir tudo nem regenerar senhas indiscriminadamente. Recursos efêmeros e write-only dependem de validação operacional. Não assumir sucesso de todos os recursos por conta da CI.

## 3. Verificações pós-apply

```powershell
aws eks update-kubeconfig --name togglemaster-eks --region us-east-2
kubectl get nodes -o wide
kubectl get pods -A
aws eks list-addons --cluster-name togglemaster-eks --region us-east-2
aws eks list-pod-identity-associations --cluster-name togglemaster-eks --region us-east-2
terraform -chdir=runtime output
```

Confirmar nodes Ready, add-ons ACTIVE, associações e conectividade privada. Verificar status RDS/Redis, SQS e DynamoDB. Testar Redis TLS autenticado e rejeição sem token a partir de workload autorizado; não imprimir credenciais. Validar ESO, montar URLs, inicializar SQL, instalar controllers e ArgoCD, implementar GitOps e testes de aplicação. Confirmar imagens SHA disponíveis e gates da CI app antes da entrega. Registrar evidências e custos. Antes do destroy, remover ALBs e outros recursos criados por controllers e preservar Bootstrap/Persistent. 
