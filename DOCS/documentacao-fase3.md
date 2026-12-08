# Tech Challenge — Fase 3
## ToggleMaster: implementação de CI/CD e infraestrutura AWS

Pós-Tech em DevOps & Cloud Architecture — FIAP

**Documento em elaboração — 03 de dezembro de 2026**

## 1. Introdução

Na fase anterior, a aplicação ToggleMaster passou de uma estrutura monolítica para uma arquitetura de microserviços executada em Kubernetes. Nesta terceira fase, o trabalho passa a considerar também a forma como esses serviços são construídos, avaliados, distribuídos e disponibilizados. O objetivo é estabelecer um processo de entrega que seja reproduzível e que permita identificar problemas antes que novas versões sejam disponibilizadas no ambiente.

A aplicação fornecida pelo desafio é composta por cinco serviços. Auth e Evaluation utilizam Go, enquanto Flag, Targeting e Analytics utilizam Python. Como o foco da atividade é DevOps e arquitetura de nuvem, procuramos preservar o código fornecido e concentrar as mudanças no processo de construção, na segurança dos containers, na infraestrutura e na entrega. Isso não significa ignorar os problemas identificados no código. Ao contrário, parte do trabalho consiste em tornar esses problemas visíveis por meio das ferramentas incorporadas à pipeline.

Este documento registra o progresso até a conclusão declarativa da infraestrutura principal e a criação dos Secrets persistentes. A entrega contínua e o provisionamento do ambiente runtime ainda não foram realizados; seus resultados serão incorporados após as próximas etapas.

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

A camada bootstrap contém o bucket S3 utilizado para armazenar o Terraform state das outras camadas. O estado do próprio bootstrap permanece local e deve ser preservado de forma segura. A camada persistent contém os repositórios ECR, os recursos de identidade relacionados ao GitHub Actions e quatro Secrets (três de banco de dados e um de cache), cujo provisionamento foi confirmado. A camada runtime reúne os recursos necessários à execução da aplicação, que poderão ser criados e removidos conforme as atividades de laboratório.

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

### 4.6. Mensageria com Amazon SQS

A implementação da mensageria foi orientada pelo requisito explícito da terceira fase de criar uma fila SQS. A fila Standard `analytics-queue` conecta o Evaluation Service, produtor dos eventos, ao Analytics Service, responsável por consumi-los e persistir os dados no DynamoDB. O código do consumidor recebe lotes de até dez mensagens e utiliza long polling de vinte segundos. A configuração adotada considera essa característica, com visibility timeout de sessenta segundos, retenção de quatro dias e criptografia gerenciada pelo SQS.

Durante a discussão técnica foi considerada a inclusão de uma Dead Letter Queue para mensagens que não pudessem ser processadas. Entretanto, a proposta foi descartada por não fazer parte do requisito da Fase 3 e por não haver necessidade funcional que justificasse sua implementação neste momento. Essa decisão reforçou a importância de utilizar o enunciado como referência de escopo. O processamento pode produzir registros duplicados caso uma mensagem seja recebida novamente após uma gravação bem-sucedida, pois a aplicação gera um UUID por processamento. A idempotência permanece uma limitação conhecida, sem alteração do código no escopo desta etapa.

### 4.7. Gerenciamento de credenciais e Secrets Manager

A escolha da estratégia de credenciais antecedeu a implementação do RDS. Em vez de utilizar senhas permanentes ou fazer com que o RDS controle diretamente o ciclo de vida do Secret, foram criados três recursos independentes no Secrets Manager, na camada persistent, com nomes previsíveis para Auth, Flag e Targeting. O provisionamento dessa camada adicionou três recursos, sem alterar ou destruir os anteriores, e a listagem da AWS confirmou a existência dos três Secrets. Nesta etapa, os recursos foram criados sem valores.

A declaração do runtime recupera seus ARNs pelo estado remoto e gera senhas alfanuméricas de 32 caracteres com recursos efêmeros do provider Random. As credenciais são enviadas ao Secrets Manager por `secret_string_wo`; a versão armazenada é recuperada de forma efêmera e fornecida ao RDS por `password_wo`. A finalidade é evitar a persistência da senha em arquivos de estado e de planejamento, preservando a mesma credencial quando o banco precisar ser recriado isoladamente. O primeiro apply e a recuperação parcial comprovaram o provisionamento com esse mecanismo; autenticação efetiva e auditoria do state permanecem pendentes. A versão corrente do Secret pode permanecer após a destruição do runtime, mas o banco associado não existirá; no próximo provisionamento espera-se gerar novas credenciais. Não foi implementada rotação automática, e a atualização do Secret e do banco não é atômica.

A integração com External Secrets Operator ainda deverá compor a connection string a partir do endpoint e dos dados do Secret, respeitando a identidade de workload. A policy de leitura do operador ainda permite recursos amplos e deverá ser revisada antes da instalação. Não foram incluídas senhas no documento.

### 4.8. Bancos relacionais com Amazon RDS

O enunciado da Fase 3 determina três instâncias PostgreSQL. Foram declaradas instâncias independentes para os serviços Auth, Flag e Targeting, com bases `auth_db`, `flags_db` e `targeting_db`, respectivamente. Os serviços utilizam a variável DATABASE_URL, e os scripts de inicialização de schema deverão ser executados na fase de implantação. O Terraform não executará SQL diretamente.

Antes de definir a classe e a versão, consultamos as opções disponíveis na AWS. A consulta confirmou PostgreSQL 16.16 com db.t4g.micro e armazenamento gp3 a partir de 20 GiB. A tentativa de filtrar classes elegíveis por uma função `unique()` não foi bem-sucedida, pois essa função não existe no JMESPath utilizado pela CLI; o atributo de elegibilidade retornou vazio. Por isso, a seleção não foi interpretada como garantia de gratuidade. As instâncias foram declaradas como Single-AZ, com 20 GiB criptografados cada, sem acesso público e com um subnet group privado compartilhado. A regra de entrada permite TCP 5432 a partir do security group associado ao EKS.

Como o ambiente é temporário, não foram habilitados backups automáticos, proteção contra exclusão ou snapshot final. Também foi desabilitada a adesão automática ao suporte estendido pago. O uso inicial de usuários administrativos por aplicação é uma simplificação que precisa ser considerada na análise de segurança. Essas escolhas reduzem complexidade e custos de laboratório, mas não representam uma configuração recomendada para produção.

### 4.9. Cache com Amazon ElastiCache

O último módulo principal foi o Redis utilizado pelo Evaluation Service. Como o cliente da aplicação não exige sharding e o cache pode ser reconstruído, a configuração utiliza um replication group com apenas um node, sem réplicas ou failover. Foi selecionado Redis OSS 7.1, classe cache.t4g.micro e parameter group default.redis7. A consulta à AWS confirmou a versão; a tentativa de consultar ofertas de node por uma operação inexistente da CLI não confirmou disponibilidade da classe na conta.

O cache foi declarado em subnets privadas, com acesso TCP 6379 restrito ao security group do EKS, criptografia em repouso e TLS obrigatório. A URL `rediss://` será consumida pela aplicação. Durante a revisão de segurança, optou-se por introduzir autenticação do Redis em vez de dispensá-la por prazo. Foi provisionado um quarto Secret persistente. A geração efêmera e o argumento write-only utilizados nos bancos foram reaproveitados para o token, recuperando a versão exata do Secret e fornecendo-a ao ElastiCache por `auth_token_wo`. O ESO recebeu autorização restrita ao novo ARN. A URL autenticada será composta no deploy, sem senha em outputs Terraform. O funcionamento do cliente TLS e a conectividade ainda dependem da validação operacional.

### 4.10. Qualidade e segurança da infraestrutura

Com a conclusão das declarações Terraform, foi implementado um workflow de integração contínua específico para a infraestrutura. A validação foi dividida em três execuções independentes do Terraform, uma para cada camada, além de TFLint, Checkov e Gitleaks. A execução não utiliza credenciais AWS nem acessa o backend remoto. Optou-se por não utilizar Terragrunt, uma vez que a divisão em módulos e camadas já atende à organização pretendida.

Durante as primeiras execuções, foram identificados problemas de compatibilidade dos lock files entre Windows e Linux e declarações indevidas do provider Random nas camadas Bootstrap e Persistent. A correção consistiu em restringir o provider ao Runtime, atualizar os checksums e explicitar as restrições de versões. O aviso do TFLint sobre o parameter group padrão do Redis foi justificado, pois não havia necessidade de criar uma configuração personalizada. A inserção desse comentário exigiu nova formatação do HCL. Ao final, todos os seis jobs foram aprovados na execução #18, após as correções e justificativas do Checkov.

Antes e durante a análise automatizada, foram realizadas adequações de segurança. As permissões do External Secrets Operator passaram a referenciar somente os Secrets previstos (inicialmente três, posteriormente quatro), e as policies de mensageria e armazenamento passaram a receber os ARNs dos módulos. O bucket de state já possuía bloqueio público e criptografia; essas configurações foram importadas para o Terraform, evitando substituição do bucket. O versionamento e a exigência de HTTPS foram aplicados com sucesso e confirmados pela AWS CLI. Dessa forma, a recuperação de versões futuras do state e o gerenciamento explícito dessas proteções passaram a integrar o código.

O primeiro relatório do Checkov apresentou 57 ocorrências. A análise foi conduzida por módulo, distinguindo riscos de segurança de controles de disponibilidade, recuperação e governança. Na rede, a atribuição automática de IP público foi desabilitada sem alterar o roteamento das subnets públicas, e o security group padrão passou a ser gerenciado sem regras de tráfego. O VPC Flow Logs foi omitido mediante justificativa de custo e caráter temporário. No EKS, foram habilitados os cinco tipos de logs do control plane, com retenção de sete dias, e reforçada a validação de endereços IPv4 /32 para acesso público. A versão 1.36 foi confirmada em suporte padrão pela API da AWS. As exceções relacionadas ao endpoint público restrito, criptografia nativa, versão e características do CloudWatch foram registradas no código, sem desabilitar o scanner globalmente.

A análise do RDS levou à habilitação da exportação de logs PostgreSQL e de upgrade, com seis grupos de logs e retenção de sete dias, além da cópia de tags para snapshots. Os controles de disponibilidade, backups e monitoramento avançado foram justificados conforme o caráter temporário do ambiente. No Redis, a proteção por TLS e rede privada foi complementada pela autenticação, cuja declaração write-only não foi reconhecida pelo scanner; foi registrada uma exceção específica sem remover a autenticação. No DynamoDB foram mantidas a criptografia padrão e a ausência de recuperação histórica. Para o bucket de state, foi definida uma política de lifecycle que protege as versões correntes e conserva versões anteriores, ainda pendente de aplicação. Nos ECRs e Secrets, foram preservados os mecanismos de criptografia existentes, com exceções documentadas para chaves dedicadas e rotação agendada.

O último SARIF inspecionado continha seis falhas ativas e 46 exceções. Após ajustes nas anotações de S3 e ECR, a execução #18 do workflow, commit `c83a7fb`, foi concluída com sucesso em 37 segundos, com todos os seis jobs aprovados. A causa específica do problema de anotação ECR não foi comprovada; o usuário informou que a única alteração foi uma quebra de linha. O SARIF final não foi inspecionado. A aprovação não representa ausência absoluta de riscos, pois parte dos controles foi conscientemente dispensada. O resultado constitui evidência da validação estática da infraestrutura, não de seu funcionamento em execução.

![Execução #18 da CI IaC](evidencias/iac-ci-18.webp)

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
  SM[Secrets Manager - provisionado] -.-> K
  CD[Argo CD - previsto] -.-> K
```

O diagrama representa a arquitetura pretendida, não um ambiente em execução. Os sete módulos principais do runtime estão declarados e os Secrets persistentes foram provisionados. ALB, controllers, aplicações e GitOps ainda dependem de implantação. A proposta é manter os serviços Kubernetes stateless, utilizando os serviços gerenciados para persistência. O KEDA será utilizado para escalonamento do Analytics Service com base na fila.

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
| SQS | 50 |
| RDS + versões de Secrets | 58 confirmadas |
| ElastiCache | 61 confirmadas |

O plan inicial do runtime confirmou 61 adições. A gestão do security group padrão e o grupo de logs EKS elevaram a previsão para 63; os seis grupos RDS, para 69; e a versão do Secret Redis, para 70. O último plan confirmou 70 adições, nenhuma alteração e nenhuma destruição. O Persistent, após a criação do quarto Secret, apresentou `No changes`, totalizando 13 recursos gerenciados. O Bootstrap passou a seis recursos após a aplicação do lifecycle. O Runtime foi provisionado e o EKS validado operacionalmente, conforme descrito adiante.

## 7. Próximas etapas e conclusão parcial

A próxima etapa consiste em sanitizar localmente as imagens Docker e suas dependências, com o Runtime já destruído. No próximo provisionamento, serão validadas as identidades dos workloads, os bancos e o cache. O cluster e a conectividade externa já foram testados. Em seguida, serão tratados os schemas, Helm, Argo CD, controllers, GitOps e a atualização automática das imagens. A estimativa AWS e o relatório de custos exigidos pelo enunciado deverão ser consolidados antes da entrega. Também será necessário comprovar o reprovisionamento após o destroy e a entrega de ponta a ponta.

Até este momento, o trabalho permitiu estabelecer uma CI funcional, validar a integração com ECR e construir de forma incremental a base de infraestrutura necessária ao ambiente Kubernetes. A implementação também evidenciou limitações importantes da aplicação e do processo de segurança, que devem permanecer visíveis durante a evolução do projeto. A conclusão definitiva ficará condicionada à validação do ambiente provisionado e à demonstração da entrega de ponta a ponta.

---
**Nota de elaboração (remover ou atualizar na versão final):** Revisão baseada no ZIP atualizado do IaC, nos resultados relatados de CLI/Terraform e no enunciado da Fase 3. O histórico da CI da aplicação foi preservado do documento anterior. Foram analisados os quatro SARIFs fornecidos; não houve execução independente de scanners, auditoria do HEAD ou execução de Terraform pelo assistente; o provisionamento foi realizado pelo aluno e registrado pelos retornos apresentados. Evidências de execução, estimativa de custos, nomes dos participantes e links de vídeo/documentação deverão ser complementados.

## Primeiro provisionamento e validação operacional

Após a aprovação da pipeline de infraestrutura, concluímos a configuração de retenção do bucket e verificamos as quotas e os créditos disponíveis. O primeiro apply do Runtime criou 67 dos 70 recursos previstos. As três instâncias PostgreSQL não foram criadas devido a um conflito de argumentos do provider AWS: mesmo definido como false, `manage_master_user_password` não podia coexistir com `password_wo`. A validação estática e o plan não haviam identificado esse conflito antes da execução.

Em vez de destruir o ambiente ou alterar as credenciais, preservamos o state e removemos o argumento conflitante. O novo plan apresentou somente três adições, sem alterações ou destruições. A segunda execução criou os bancos e o plan subsequente confirmou que a infraestrutura correspondia à configuração. Esse cenário demonstrou a utilidade da separação entre a geração das credenciais, o armazenamento no Secrets Manager e a leitura da versão exata durante a criação dos bancos. A conexão autenticada ainda deverá ser testada.

A validação do Kubernetes também apresentou resultados positivos. Os dois nodes estavam Ready, em subnets privadas distintas, e os oito pods dos componentes de sistema estavam Running, sem reinicializações. Um pod temporário conseguiu resolver um domínio externo e obter HTTP 200 via HTTPS. O cliente utilizado não validava certificados TLS, de modo que o teste se restringiu à conectividade. O pod foi removido ao término. Não foram necessários ajustes manuais de rede ou nos nodes.

A etapa evidenciou a importância de preparar a arquitetura e os controles de qualidade antes da criação dos recursos, mas também demonstrou que testes operacionais continuam indispensáveis. A destruição isolada do Runtime foi concluída em seguida, conforme os resultados apresentados na seção seguinte. A validação dos bancos, Redis e aplicação foi adiada para o próximo provisionamento, permitindo trabalhar localmente nas imagens e nos manifests enquanto a infraestrutura estiver desativada. A duração do provisionamento não foi registrada nos retornos disponíveis.

## Destruição controlada do ambiente

Após concluir o provisionamento e confirmar que o plan não apresentava alterações, optamos por destruir o Runtime antes de instalar os controllers ou os microserviços. A operação removeu os 70 recursos gerenciados em oito minutos e 53 segundos, com código de saída zero. A consulta ao state do Runtime não retornou endereços. Em seguida, executamos o plan do Persistent, que não apresentou divergências. Dessa forma, foi possível comprovar que os repositórios de imagens, as permissões de publicação e os containers de Secrets permaneciam disponíveis mesmo após a remoção da infraestrutura de execução. O Bootstrap não foi alvo da destruição, embora não tenha sido apresentado um novo plan dessa camada.

Esse resultado representa uma validação prática da separação das camadas e da estratégia de controle de custos. Em vez de manter o cluster e os bancos ativos durante as correções de software, podemos trabalhar localmente nas imagens e dependências e voltar a provisionar o ambiente quando necessário. Ainda será preciso validar a recriação integral após o destroy, os acessos autenticados aos bancos e ao cache, as permissões dos workloads e a entrega da aplicação. A ausência de recursos no state não constitui, isoladamente, uma auditoria de todos os recursos ou custos da conta AWS.


## Preparação da entrega contínua e integração com a infraestrutura

Após a revisão das imagens, retomamos os manifests Kubernetes desenvolvidos na fase anterior. A principal dificuldade foi adaptar uma aplicação já existente a um ambiente gerenciado, sem transformar o trabalho em uma refatoração do código. A preparação do chart passou a considerar as identidades numéricas dos containers, as verificações HTTP de saúde e a separação entre parâmetros comuns e credenciais. Optamos por manter um único chart para os cinco serviços, aproveitando as semelhanças entre os manifests e preservando as particularidades de cada workload.

A integração com o Secrets Manager exigiu uma revisão pontual da infraestrutura. As credenciais de banco e cache já eram tratadas pelo Terraform, mas a chave administrativa do Auth e a API Key do Evaluation possuíam ciclos de vida diferentes. Criamos dois novos Secrets persistentes, sem cadastrar seus valores no código, e ampliamos a política do External Secrets Operator apenas para os respectivos ARNs. O plano e a aplicação da camada persistente confirmaram duas adições sem alterações ou destruições; o plano do runtime manteve as 70 adições previstas. Decidimos adiar o novo provisionamento para evitar consumo de créditos enquanto os manifests estavam sendo preparados.

Outro ponto discutido foi a exposição dos serviços. Em vez de disponibilizar uma porta pública por microserviço ou criar cinco subdomínios, mantivemos a ideia de roteamento por prefixos da fase anterior. A utilização de URL Rewrite no ALB permite que as rotas externas sejam diferentes das rotas implementadas pelas aplicações. Incluímos o Analytics para permitir a consulta de saúde, reconhecendo que o endpoint estará indisponível quando o KEDA reduzir o número de réplicas a zero. A utilização de HTTPS trouxe uma dependência adicional: o endereço padrão do ALB não fornece um certificado público para a aplicação. Optamos por utilizar um subdomínio existente e um certificado ACM público não exportável, mantendo a validação DNS fora do ciclo de vida do runtime. A atualização manual do CNAME foi considerada suficiente para o laboratório.

As imagens disponíveis no ECR foram consultadas antes de substituir os placeholders do chart. Encontramos uma tag baseada no mesmo commit nos cinco repositórios, o que facilita a rastreabilidade da implantação. Essa evidência não representa aprovação de todos os gates da CI. Até este checkpoint, foram realizadas verificações de lint e renderização dos manifests, incluindo os ExternalSecrets e o Ingress com o certificado definitivo. Ainda não instalamos o Argo CD nem os controllers no novo runtime. O próximo passo será compreender o modelo GitOps, preparar a sincronização e depois validar a solução com as dependências reais. As evidências de funcionamento, autoscaling, segurança e entrega contínua serão incorporadas após a homologação, evitando descrever como concluído aquilo que foi apenas configurado.

