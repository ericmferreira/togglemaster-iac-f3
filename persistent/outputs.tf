output "ecr_repository_urls" {
  description = "URLs dos repositórios ECR"
  value = {
    for service, repository in aws_ecr_repository.microservices :
    service => repository.repository_url
  }
}

output "github_actions_ecr_publisher_role_arn" {
  description = "ARN da IAM Role utilizada pelo GitHub Actions para publicar imagens no ECR"

  value = aws_iam_role.github_actions_ecr_publisher.arn
}