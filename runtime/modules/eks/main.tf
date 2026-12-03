resource "aws_eks_cluster" "main" {
  #checkov:skip=CKV_AWS_39:Public endpoint required for remote administration and restricted to authorized IPv4 addresses.
  #checkov:skip=CKV_AWS_58:EKS Kubernetes 1.28 and later provides default envelope encryption using an AWS-owned KMS key.
  #checkov:skip=CKV_AWS_339:Kubernetes 1.36 is confirmed by the AWS EKS API to be under standard support until August 2027.
  #checkov:skip=CKV_AWS_38:Terraform input validation restricts public endpoint access to valid IPv4 /32 CIDRs.
  name     = var.cluster_name
  version  = var.cluster_version
  role_arn = var.cluster_role_arn

  bootstrap_self_managed_addons = false

  enabled_cluster_log_types = [
    "api",
    "audit",
    "authenticator",
    "controllerManager",
    "scheduler"
  ]

  vpc_config {
    subnet_ids              = var.private_subnet_ids
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs     = var.public_access_cidrs
  }

  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = true
  }

  upgrade_policy {
    support_type = "STANDARD"
  }

  depends_on = [
    aws_cloudwatch_log_group.eks
  ]

  tags = {
    Name = var.cluster_name
  }
}

resource "aws_eks_node_group" "main" {
  cluster_name    = aws_eks_cluster.main.name
  node_group_name = "${var.cluster_name}-workers"
  node_role_arn   = var.node_role_arn
  subnet_ids      = var.private_subnet_ids

  version        = aws_eks_cluster.main.version
  ami_type       = "AL2023_x86_64_STANDARD"
  capacity_type  = var.node_capacity_type
  instance_types = var.node_instance_types
  disk_size      = var.node_disk_size

  scaling_config {
    min_size     = var.node_min_size
    desired_size = var.node_desired_size
    max_size     = var.node_max_size
  }

  update_config {
    max_unavailable = 1
  }

  tags = {
    Name = "${var.cluster_name}-workers"
  }

  depends_on = [
    aws_eks_addon.pod_identity_agent,
    aws_eks_addon.vpc_cni
  ]
}