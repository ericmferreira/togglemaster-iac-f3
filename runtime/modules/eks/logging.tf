resource "aws_cloudwatch_log_group" "eks" {
  #checkov:skip=CKV_AWS_158:CloudWatch Logs provides default AES-256 encryption at rest. A dedicated KMS key is not required for this academic environment.
  #checkov:skip=CKV_AWS_338:Seven-day log retention intentionally selected for the temporary academic environment.

  name              = "/aws/eks/${var.cluster_name}/cluster"
  retention_in_days = 7

  tags = {
    Name = "${var.cluster_name}-logs"
  }
}