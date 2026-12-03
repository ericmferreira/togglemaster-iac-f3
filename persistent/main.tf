
resource "aws_ecr_repository" "microservices" {
  #checkov:skip=CKV_AWS_136:Container images are encrypted at rest using AES-256. Existing repositories retain their encryption configuration to avoid unnecessary replacement.

  for_each = var.enable_ecr ? var.ecr_repositories : toset([])

  name                 = "togglemaster-${each.value}"
  image_tag_mutability = "IMMUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }

  tags = {
    Project     = "ToggleMaster-Fase3"
    Environment = "Persistent"
    Service     = each.value
  }
}

resource "aws_iam_openid_connect_provider" "github_actions" {
  url = "https://token.actions.githubusercontent.com"

  client_id_list = [
    "sts.amazonaws.com"
  ]
}

data "aws_iam_policy_document" "github_actions_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github_actions.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:ericmferreira@59850996/togglemaster-app-f3@1481351834:ref:refs/heads/main"
      ]
    }
  }
}

resource "aws_iam_role" "github_actions_ecr_publisher" {
  name               = "ToggleMaster-GitHubActions-ECR-Publisher"
  assume_role_policy = data.aws_iam_policy_document.github_actions_assume_role.json
}

data "aws_iam_policy_document" "github_actions_ecr_publish" {
  statement {
    sid       = "ECRAuthentication"
    effect    = "Allow"
    actions   = ["ecr:GetAuthorizationToken"]
    resources = ["*"]
  }

  statement {
    sid    = "ECRPush"
    effect = "Allow"

    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:InitiateLayerUpload",
      "ecr:UploadLayerPart",
      "ecr:CompleteLayerUpload",
      "ecr:PutImage",
      "ecr:BatchGetImage"
    ]

    resources = [
      for repository in values(aws_ecr_repository.microservices) :
      repository.arn
    ]
  }
}

resource "aws_iam_policy" "github_actions_ecr_publish" {
  name        = "ToggleMaster-GitHubActions-ECR-Publish"
  description = "Permite ao GitHub Actions publicar imagens nos repositorios ECR do ToggleMaster"
  policy      = data.aws_iam_policy_document.github_actions_ecr_publish.json
}

resource "aws_iam_role_policy_attachment" "github_actions_ecr_publish" {
  role       = aws_iam_role.github_actions_ecr_publisher.name
  policy_arn = aws_iam_policy.github_actions_ecr_publish.arn
}