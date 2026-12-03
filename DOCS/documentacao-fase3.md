# Tech Challenge — Fase 3
## ToggleMaster: implementação de CI/CD e infraestrutura AWS

Pós-Tech em DevOps & Cloud Architecture — FIAP

**Documento em elaboração — 03 de dezembro de 2026**

## 1. Introdução

Na fase anterior, a aplicação ToggleMaster passou de uma estrutura monolítica para uma arquitetura de microserviços executada em Kubernetes. Nesta terceira fase, o trabalho passa a considerar também a forma como esses serviços são construídos, avaliados, distribuídos e disponibilizados. O objetivo é estabelecer um processo de entrega que seja reproduzível e que permita identificar problemas antes que novas versões sejam disponibilizadas no ambiente.

A aplicação fornecida pelo desafio é composta por cinco serviços. Auth e Evaluation utilizam Go, enquanto Flag, Targeting e Analytics utilizam Python. Como o foco da atividade é DevOps e arquitetura de nuvem, procuramos preservar o código fornecido e concentrar as mudanças no processo de construção, na segurança dos containers, na infraestrutura e na entrega. Isso não significa ignorar os problemas identificados no código. Ao contrário, parte do trabalho consiste em tornar esses problemas visíveis por meio das ferramentas incorporadas à pipeline.

Este documento registra o progresso até a implementação declarativa do DynamoDB. A entrega contínua e o provisionamento do ambiente runtime ainda não foram realizados; seus resultados serão incorporados após as próximas etapas.

## 2. Organização do projeto

Uma das primeiras decisões foi separar a aplicação da infraestrutura como código. O repositório `togglemaster-app-f3` passou a concentrar os microserviços e os workflows do GitHub Actions, enquanto `togglemaster-iac-f3` passou a reunir as configurações Terraform. A separação permite que alterações na infraestrutura não sejam confundidas com modificações nos serviços e facilita a evolução independente de cada conjunto de recursos.

O projeto foi organizado de forma incremental. Em vez de implementar toda a infraestrutura e executar um único provisionamento para descobrir os problemas, optamos por validar os módulos conforme eram desenvolvidos. A utilização de commits com escopos, seguindo Conventional Commits, também foi adotada para que fosse possível identificar com mais facilidade as alterações relacionadas à rede, identidade, EKS ou outros componentes.

## 3. Integração contínua

### 3.1. Estrutura dos workflows

O processo de integração contínua utiliza GitHub Actions. Um workflow principal é responsável pelo acionamento das verificações e pela execução de um workflow reutilizável para cada microserviço. Essa organização evita a necessidade de manter cinco pipelines praticamente idênticas e permite que particularidades de cada linguagem sejam tratadas a partir de parâmetros.

A execução matricial foi configurada sem fail-fast, para que uma falha em um serviço não interrompa a coleta de resultados dos demais. Além da verificação global de segredos com Gitleaks, cada serviço possui jobs independentes de qualidade, análise estática, composição de software e construção de imagem.

### 3.2. Qualidade de código e segurança

As verificações iniciais demonstraram que uma pipeline funcional não necessariamente termina com todos os jobs aprovados. O Ruff identificou problemas nos serviços Python, enquanto as verificações Go encontraram dificuldades relacionadas às dependências e aos registros do go.sum. Para Python, não foram identificados testes unitários fornecidos pelo desafio, motivo pelo qual a validação de compilação foi utilizada como verificação complementar, sem apresentá-la como substituta de testes.

O Gitleaks foi incorporado para analisar a presença de segredos no repositório. Para análise estática, foi utilizado o Horusec. Durante a implementação, a versão estável v2.8.0 apresentou um problema na detecção do Docker no ambiente do runner. A atualização para a versão v2.9.0-beta.3, acompanhada de logs de depuração, permitiu gerar os relatórios SARIF dos cinco serviços. Essa experiência reforçou a necessidade de distinguir uma falha operacional da ferramenta de uma reprovação causada por um problema real do código analisado.

A análise de dependências foi complementada pelo Trivy em modo filesystem. As imagens construídas também passaram a ser analisadas pelo Trivy, em uma etapa distinta. A política adotada estabelece bloqueio para achados HIGH e CRITICAL, inclusive quando ainda não há correção disponível. Os relatórios são gerados antes do bloqueio, para que as informações permaneçam disponíveis mesmo quando a execução é reprovada.

### 3.3. Construção e distribuição de containers

Os Dockerfiles passaram por verificação com Hadolint, com bloqueio no nível error. A construção das imagens foi realizada utilizando Docker Buildx e cache do GitHub Actions. A execução validou a construção dos cinco containers e sua disponibilidade no Docker local de cada runner.

Além dos relatórios SARIF, foi incorporada a geração de uma Software Bill of Materials (SBOM), no formato CycloneDX, para cada imagem. A geração anterior ao gate de segurança permite preservar a relação dos componentes mesmo em uma execução reprovada. Os artefatos foram configurados com retenção de 30 dias.

Para a distribuição, foi utilizado o Amazon ECR. A autenticação do GitHub Actions com a AWS passou a utilizar OIDC, permitindo a obtenção de credenciais temporárias e evitando a manutenção de Access Keys permanentes nos secrets do repositório. A role possui permissões de publicação limitadas aos repositórios da aplicação, e a relação de confiança restringe a identidade do workflow à branch main do repositório autorizado.

A publicação foi testada de forma controlada: durante a validação da integração, o bloqueio do Trivy de imagem foi temporariamente flexibilizado. As cinco imagens foram publicadas com sucesso. Ao final, as imagens de teste foram removidas e a configuração bloqueante foi restaurada. Essa alteração temporária não representa uma aprovação dos achados de segurança nem uma política de exceção permanente.

### 3.4. Resultados e limitações da CI

O histórico das execuções registrou inicialmente 1.733 alertas abertos no GitHub Code Scanning, passando posteriormente a 1.776. Esses números correspondem a alertas observados na interface, e não necessariamente a vulnerabilidades únicas. Também foram observados relatórios SARIF e SBOMs para os cinco serviços.

A CI foi considerada funcional para o escopo implementado. Contudo, os jobs independentes ainda não estabelecem uma barreira global de publicação: uma falha em outro job pode não impedir um container-build aprovado de publicar sua imagem. Essa questão deverá ser revista antes de caracterizar a entrega como integralmente protegida. O tratamento de reexecuções com tags imutáveis, o hardening das imagens e a avaliação de dependências permanecem registrados como melhorias. Os problemas de código, testes e dependências da aplicação não foram ocultados para produzir artificialmente uma pipeline verde.

## 4. Infraestrutura como código

### 4.1. Separação dos ciclos de vida

A infraestrutura foi dividida em três camadas Terraform: bootstrap, persistent e runtime. Essa organização surgiu principalmente da necessidade de preservar recursos utilizados durante o desenvolvimento sem manter todo o ambiente AWS provisionado continuamente.

A camada bootstrap contém o bucket S3 utilizado para armazenar o Terraform state das outras camadas. O estado do próprio bootstrap permanece local e deve ser preservado de forma segura. A camada persistent contém os repositórios ECR e os recursos de identidade relacionados ao GitHub Actions. A camada runtime reúne os recursos necessários à execução da aplicação, que poderão ser criados e removidos conforme as atividades de laboratório.

Os estados de persistent e runtime são armazenados em chaves distintas no S3, com criptografia e locking por arquivo. Isso dispensa a utilização de uma tabela DynamoDB especificamente para locking. Durante a migração dos repositórios, foram realizadas as etapas de inicialização e validação das três camadas. O bucket e a camada persistent já estavam provisionados; o runtime permaneceu sem apply.

### 4.2. Rede e conectividade

A rede foi projetada na região us-east-2, utilizando uma VPC com bloco 10.0.0.0/16. Foram definidas duas subnets públicas e duas privadas, distribuídas entre duas zonas de disponibilidade.

| Zona | Subnet pública | Subnet privada |
|---|---|---|
| us-east-2a | 10.0.10.0/24 | 10.0.100.0/24 |
| us-east-2b | 10.0.20.0/24 | 10.0.200.0/24 |

As subnets públicas utilizam rotas para um Internet Gateway, enquanto a saída das privadas foi planejada por meio de um NAT Gateway com Elastic IP na primeira zona. A escolha de apenas um NAT Gateway considera o custo do ambiente acadêmico. Em contrapartida, ela introduz dependência de uma única zona para a saída à internet e pode gerar tráfego entre zonas, sendo uma limitação da arquitetura de laboratório.

As subnets foram identificadas com tags utilizadas na descoberta de load balancers pelo Kubernetes. Também foram expostos outputs separados para subnets públicas e privadas, evitando que outros módulos precisem interpretar novamente a estrutura interna da rede.

### 4.3. Identidade e permissões

Antes do EKS, foram declaradas as IAM Roles utilizadas pelo control plane, pelos worker nodes e pelos componentes que necessitam acessar APIs da AWS. Essa separação permite que os serviços recebam permissões de acordo com suas funções, em vez de compartilhar credenciais ou atribuir permissões amplas aos nodes.

A integração escolhida foi EKS Pod Identity. O Evaluation Service deverá receber permissão de envio de mensagens à fila SQS, enquanto o Analytics Service poderá consumir e excluir mensagens e registrar eventos no DynamoDB. O KEDA deverá consultar os atributos da fila para realizar o escalonamento. Também foram previstas roles para o VPC CNI, External Secrets Operator e AWS Load Balancer Controller.

O acesso administrativo ao cluster foi declarado por meio do modo API e do bootstrap da identidade criadora. Não foi criada uma role administrativa adicional nesta etapa. Para uso operacional, deve-se utilizar um principal IAM adequado, evitando acesso rotineiro com a identidade root. As permissões efetivas serão verificadas quando o ambiente for provisionado.

### 4.4. Amazon EKS

A implementação do EKS foi dividida em etapas, começando pelo control plane, seguida do managed node group, dos add-ons gerenciados e das associações de identidade. Essa divisão permitiu acompanhar o crescimento do plano Terraform e facilitou a identificação das dependências entre os recursos.

O control plane foi declarado para utilização das subnets privadas, com endpoint privado habilitado e endpoint público restrito a um CIDR configurável. A versão do Kubernetes é parametrizada e deve ter sua disponibilidade confirmada antes do provisionamento.

Para o node group, foram consideradas as instâncias elegíveis apresentadas pela própria conta AWS. A experiência da fase anterior, em que a capacidade disponível em um único node limitava os testes de escalonamento, motivou a escolha de dois nodes m7i-flex.large. Cada instância oferece dois vCPUs e 8 GiB de memória conforme a consulta realizada. Foram definidos dois nodes como capacidade mínima e desejada, com limite máximo de três. O limite, isoladamente, não representa uma implementação de autoscaling de nodes. A escolha busca oferecer espaço para os serviços e operadores do Kubernetes sem ampliar desnecessariamente o custo do laboratório.

O sistema operacional declarado foi Amazon Linux 2023 x86_64, com 30 GiB de disco por node e capacidade On-Demand. A elegibilidade do tipo de instância não foi interpretada como garantia de gratuidade ou disponibilidade.

Como o bootstrap automático dos add-ons foi desabilitado, foram declarados o Amazon VPC CNI, CoreDNS, kube-proxy e EKS Pod Identity Agent. A configuração estabelece dependências de criação entre os componentes de identidade, rede e nodes. O funcionamento dessa sequência ainda dependerá da validação operacional, especialmente da inicialização dos add-ons que precedem os nodes.

As associações Pod Identity foram declaradas para os respectivos namespaces e Service Accounts. Esses nomes servirão de referência durante a configuração dos Helm Charts. Até este ponto, o Terraform conseguiu validar as declarações; ainda não foi comprovado que os Pods assumem as roles ou que o cluster consegue executar workloads.

### 4.5. DynamoDB

O primeiro serviço de dados implementado após o EKS foi o DynamoDB, utilizado pelo Analytics Service. Antes da criação do módulo, consultamos os recursos da conta AWS para verificar a existência de uma tabela anterior. A consulta retornou uma lista vazia, descartando a necessidade de importação de dados ou recursos da fase anterior.

A análise do README e do código Python confirmou que a tabela esperada é `ToggleMasterAnalytics`, com chave de particionamento `event_id` do tipo String. A aplicação gera um UUID para cada evento e grava os dados por meio da operação PutItem. Não foram identificadas consultas que exigissem índices secundários ou uma chave de ordenação. Por esse motivo, apenas a chave de particionamento precisou ser declarada na infraestrutura.

A cobrança On-Demand foi selecionada devido à utilização intermitente do ambiente. A recuperação point-in-time e a proteção contra exclusão foram desabilitadas, considerando que os dados do laboratório poderão ser descartados. Essas escolhas não devem ser generalizadas para um ambiente de produção.

A tabela foi integrada à camada runtime, com outputs para nome, ARN e identificador. A aplicação utiliza o nome da tabela por variável de ambiente e inicializa os clientes AWS pela cadeia padrão de credenciais do boto3, permitindo a futura integração com Pod Identity sem inserir credenciais permanentes no código.

## 5. Arquitetura prevista para execução

```mermaid
flowchart TD
  G[GitHub Actions - CI] --> E[ECR - persistent]
  E -. imagens .-> K[EKS - runtime]
  A[ALB - previsto] -.-> K
  K --> AU[Auth]
  K --> F[Flag]
  K --> T[Targeting]
  K --> EV[Evaluation]
  K --> AN[Analytics]
  AU -.-> R1[RDS Auth]
  F -.-> R2[RDS Flag]
  T -.-> R3[RDS Targeting]
  EV -.-> R[ElastiCache Redis]
  EV -.-> Q[SQS analytics-queue]
  Q -.-> AN
  AN -.-> D[DynamoDB ToggleMasterAnalytics]
  SM[Secrets Manager - previsto] -.-> K
  CD[Argo CD - previsto] -.-> K
```

O diagrama representa a arquitetura pretendida, não um ambiente em execução. O EKS e DynamoDB estão declarados, enquanto ALB, SQS, RDS, Redis, Secrets Manager e GitOps ainda dependem das próximas etapas. A proposta é manter os serviços Kubernetes stateless, utilizando os serviços gerenciados para persistência. O KEDA será utilizado para escalonamento do Analytics Service com base na fila.

## 6. Validação incremental e evidências

As etapas foram acompanhadas por Terraform fmt, init quando necessário, validate e plan. O número de adições evoluiu conforme os componentes foram declarados:

| Etapa | Adições |
|---|---:|
| Rede e IAM | 37 |
| Control plane | 38 |
| Managed node group | 39 |
| Managed add-ons | 43 |
| Pod Identity | 48 |
| Outputs EKS | 48 |
| DynamoDB | 49 esperadas; validação sem erros relatada |

Esses resultados demonstram o avanço das declarações Terraform, e não a criação efetiva dos recursos. Os testes de provisionamento, registro dos nodes, funcionamento dos add-ons, conectividade, autenticação e entrega permanecem pendentes. As evidências de execução serão incorporadas após essas atividades.

## 7. Próximas etapas e conclusão parcial

O próximo módulo será o SQS, que conecta Evaluation e Analytics. Em seguida, serão implementados os bancos PostgreSQL, o Redis e o gerenciamento de secrets. Após a conclusão das declarações, será possível realizar o provisionamento controlado do runtime, validar os componentes e avançar para Helm, Argo CD, controllers e GitOps. As estimativas de custos e os resultados de execução serão revisados com base nos recursos realmente utilizados.

Até este momento, o trabalho permitiu estabelecer uma CI funcional, validar a integração com ECR e construir de forma incremental a base de infraestrutura necessária ao ambiente Kubernetes. A implementação também evidenciou limitações importantes da aplicação e do processo de segurança, que devem permanecer visíveis durante a evolução do projeto. A conclusão definitiva ficará condicionada à validação do ambiente provisionado e à demonstração da entrega de ponta a ponta.

---
**Nota de elaboração (remover ou atualizar na versão final):** Texto inicial fundamentado nos README/checkpoint anteriores, ZIP IaC anterior ao EKS, arquivos do analytics e confirmações de implementação na conversa. Não foi auditado o HEAD atual nem executado Terraform nesta sessão de documentação. Não foram inseridos resultados de apply, capturas ou custos não confirmados. Referências oficiais, evidências e exigências específicas do enunciado deverão ser complementadas na versão final.
