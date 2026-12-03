# -----------------------------------------------------------------------------
# IAM - Identity and Access Management
#
# Este arquivo centraliza a definição de IAM Roles e suas respectivas
# associações de permissões.
#
# Conceitos principais:
# - IAM Role: identidade que pode ser assumida por um serviço, aplicação
#   ou entidade autorizada.
# - Trust Policy: define quais entidades podem assumir a IAM Role.
# - Permissions Policy: define quais ações e recursos são permitidos
#   após a Role ser assumida.
# - Policy Attachment: associa uma Permissions Policy a uma IAM Role.
#
# As permissões podem utilizar AWS Managed Policies ou Customer Managed
# Policies, conforme os requisitos de cada ambiente.
#
# Princípio de segurança: aplicar o menor privilégio necessário,
# concedendo somente as permissões exigidas por cada identidade.
# -----------------------------------------------------------------------------

resource "aws_iam_role" "eks_cluster" {
  name = "ToggleMaster-EKS-Cluster-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"

        Principal = {
          Service = "eks.amazonaws.com"
        }

        Action = "sts:AssumeRole"
    }]
  })
  tags = {
    Name = "ToggleMaster-EKS-Cluster-Role"
  }
}

resource "aws_iam_role_policy_attachment" "eks_cluster" {
  role       = aws_iam_role.eks_cluster.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

resource "aws_iam_role" "eks_nodes" {
  name = "ToggleMaster-EKS-Node-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "ec2.amazonaws.com"
      }
      Action = "sts:AssumeRole"
    }]
  })

  tags = {
    Name = "ToggleMaster-EKS-Node-Role"
  }
}

resource "aws_iam_role_policy_attachment" "eks_nodes_worker" {
  role       = aws_iam_role.eks_nodes.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
}

resource "aws_iam_role_policy_attachment" "eks_nodes_ecr" {
  role       = aws_iam_role.eks_nodes.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPullOnly"
}

resource "aws_iam_role" "vpc_cni" {
  name = "ToggleMaster-VPC-CNI-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"
      Principal = {
        Service = "pods.eks.amazonaws.com"
      }
      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }]
  })

  tags = {
    Name = "ToggleMaster-VPC-CNI-Role"
  }
}

resource "aws_iam_role_policy_attachment" "vpc_cni" {
  role       = aws_iam_role.vpc_cni.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
}

resource "aws_iam_role" "external_secrets" {
  name = "ToggleMaster-External-Secrets-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Service = "pods.eks.amazonaws.com"
      }

      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }]
  })

  tags = {
    Name = "ToggleMaster-External-Secrets-Role"
  }
}

data "aws_iam_policy_document" "external_secrets" {
  statement {
    sid    = "ReadSecretsManager"
    effect = "Allow"

    actions = [
      "secretsmanager:GetResourcePolicy",
      "secretsmanager:GetSecretValue",
      "secretsmanager:DescribeSecret",
      "secretsmanager:ListSecretVersionIds"
    ]

    resources = values(var.database_secret_arns)
  }
}

resource "aws_iam_policy" "external_secrets" {
  name        = "ToggleMaster-External-Secrets-Policy"
  description = "Permite leitura de segredos no AWS Secrets Manager"

  policy = data.aws_iam_policy_document.external_secrets.json
}

resource "aws_iam_role_policy_attachment" "external_secrets" {
  role       = aws_iam_role.external_secrets.name
  policy_arn = aws_iam_policy.external_secrets.arn
}

resource "aws_iam_role" "aws_load_balancer_controller" {
  name = "ToggleMaster-AWS-Load-Balancer-Controller-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Service = "pods.eks.amazonaws.com"
      }

      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }]
  })

  tags = {
    Name = "ToggleMaster-AWS-Load-Balancer-Controller-Role"
  }
}

data "aws_iam_policy_document" "aws_load_balancer_controller" {
  source_policy_documents = [
    file("${path.module}/policies/aws-load-balancer-controller-iam-policy.json")
  ]
}

resource "aws_iam_policy" "aws_load_balancer_controller" {
  name        = "ToggleMaster-AWS-Load-Balancer-Controller-Policy"
  description = "Permissions for AWS Load Balancer Controller"

  policy = data.aws_iam_policy_document.aws_load_balancer_controller.json
}

resource "aws_iam_role_policy_attachment" "aws_load_balancer_controller" {
  role       = aws_iam_role.aws_load_balancer_controller.name
  policy_arn = aws_iam_policy.aws_load_balancer_controller.arn
}

resource "aws_iam_role" "evaluation_service" {
  name = "ToggleMaster-Evaluation-Service-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Service = "pods.eks.amazonaws.com"
      }

      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }]
  })

  tags = {
    Name = "ToggleMaster-Evaluation-Service-Role"
  }
}

data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

data "aws_region" "current" {}

data "aws_iam_policy_document" "evaluation_service" {
  statement {
    sid    = "SendMessagesToAnalyticsQueue"
    effect = "Allow"

    actions = [
      "sqs:SendMessage"
    ]

    resources = [
      "arn:${data.aws_partition.current.partition}:sqs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:analytics-queue"
    ]
  }
}

resource "aws_iam_policy" "evaluation_service" {
  name        = "ToggleMaster-Evaluation-Service-Policy"
  description = "Permite publicar mensagens na fila Analytics"

  policy = data.aws_iam_policy_document.evaluation_service.json
}

resource "aws_iam_role_policy_attachment" "evaluation_service" {
  role       = aws_iam_role.evaluation_service.name
  policy_arn = aws_iam_policy.evaluation_service.arn
}

resource "aws_iam_role" "analytics_service" {
  name = "ToggleMaster-Analytics-Service-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Service = "pods.eks.amazonaws.com"
      }

      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }]
  })

  tags = {
    Name = "ToggleMaster-Analytics-Service-Role"
  }
}

data "aws_iam_policy_document" "analytics_service" {

  # SQS - Consumo de mensagens
  statement {
    sid    = "ConsumeAnalyticsQueue"
    effect = "Allow"

    actions = [
      "sqs:ReceiveMessage",
      "sqs:DeleteMessage"
    ]

    resources = [
      "arn:${data.aws_partition.current.partition}:sqs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:analytics-queue"
    ]
  }

  statement {
    sid    = "WriteAnalyticsRecords"
    effect = "Allow"

    actions = [
      "dynamodb:PutItem"
    ]

    resources = [
      "arn:${data.aws_partition.current.partition}:dynamodb:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:table/ToggleMasterAnalytics"
    ]
  }
}

resource "aws_iam_policy" "analytics_service" {
  name        = "ToggleMaster-Analytics-Service-Policy"
  description = "Permite consumir mensagens SQS e gravar registros no DynamoDB"

  policy = data.aws_iam_policy_document.analytics_service.json
}

resource "aws_iam_role_policy_attachment" "analytics_service" {
  role       = aws_iam_role.analytics_service.name
  policy_arn = aws_iam_policy.analytics_service.arn
}

resource "aws_iam_role" "keda_operator" {
  name = "ToggleMaster-KEDA-Operator-Role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [{
      Effect = "Allow"

      Principal = {
        Service = "pods.eks.amazonaws.com"
      }

      Action = [
        "sts:AssumeRole",
        "sts:TagSession"
      ]
    }]
  })

  tags = {
    Name = "ToggleMaster-KEDA-Operator-Role"
  }
}

data "aws_iam_policy_document" "keda_operator" {
  statement {
    sid    = "ReadAnalyticsQueueAttributes"
    effect = "Allow"

    actions = [
      "sqs:GetQueueAttributes"
    ]

    resources = [
      "arn:${data.aws_partition.current.partition}:sqs:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:analytics-queue"
    ]
  }
}

resource "aws_iam_policy" "keda_operator" {
  name        = "ToggleMaster-KEDA-Operator-Policy"
  description = "Permite consultar os atributos da fila SQS do ToggleMaster"

  policy = data.aws_iam_policy_document.keda_operator.json
}

resource "aws_iam_role_policy_attachment" "keda_operator" {
  role       = aws_iam_role.keda_operator.name
  policy_arn = aws_iam_policy.keda_operator.arn
}