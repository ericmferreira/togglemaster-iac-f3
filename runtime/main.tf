module "network" {
  source = "./modules/network"

  vpc_cidr = var.vpc_cidr
  subnets  = var.subnets
}


module "iam" {
  source = "./modules/iam"

  database_secret_arns    = data.terraform_remote_state.persistent.outputs.database_secret_arns
  sqs_queue_arn           = module.sqs.queue_arn
  dynamodb_table_arn      = module.dynamodb.table_arn
  redis_secret_arn        = data.terraform_remote_state.persistent.outputs.redis_secret_arn
  application_secret_arns = data.terraform_remote_state.persistent.outputs.application_secret_arns
}


module "eks" {
  source = "./modules/eks"

  # CONTROL PLANE
  cluster_name        = var.eks_cluster_name
  cluster_version     = var.eks_cluster_version
  cluster_role_arn    = module.iam.eks_cluster_role_arn
  private_subnet_ids  = module.network.private_subnet_ids
  public_access_cidrs = var.eks_public_access_cidrs

  # MANAGED NODE GROUP
  node_role_arn       = module.iam.eks_node_role_arn
  node_instance_types = var.eks_node_instance_types
  node_capacity_type  = var.eks_node_capacity_type
  node_disk_size      = var.eks_node_disk_size
  node_min_size       = var.eks_node_min_size
  node_desired_size   = var.eks_node_desired_size
  node_max_size       = var.eks_node_max_size

  # MANAGED ADD-ONS
  vpc_cni_role_arn = module.iam.vpc_cni_role_arn

  # POD IDENTITY ASSOCIATIONS
  external_secrets_role_arn             = module.iam.external_secrets_role_arn
  aws_load_balancer_controller_role_arn = module.iam.aws_load_balancer_controller_role_arn
  evaluation_service_role_arn           = module.iam.evaluation_service_role_arn
  analytics_service_role_arn            = module.iam.analytics_service_role_arn
  keda_operator_role_arn                = module.iam.keda_operator_role_arn

  depends_on = [
    module.network,
    module.iam
  ]
}

module "dynamodb" {
  source = "./modules/dynamodb"

  table_name                     = var.dynamodb_table_name
  billing_mode                   = var.dynamodb_billing_mode
  partition_key                  = var.dynamodb_partition_key
  partition_key_type             = var.dynamodb_partition_key_type
  deletion_protection_enabled    = var.dynamodb_deletion_protection_enabled
  point_in_time_recovery_enabled = var.dynamodb_point_in_time_recovery_enabled
}

module "sqs" {
  source = "./modules/sqs"

  queue_name                 = var.sqs_queue_name
  visibility_timeout_seconds = var.sqs_visibility_timeout_seconds
  message_retention_seconds  = var.sqs_message_retention_seconds
  receive_wait_time_seconds  = var.sqs_receive_wait_time_seconds
}

module "rds" {
  source = "./modules/rds"

  # NETWORKING
  name_prefix                   = var.rds_name_prefix
  vpc_id                        = module.network.vpc_id
  private_subnet_ids            = module.network.private_subnet_ids
  eks_cluster_security_group_id = module.eks.cluster_security_group_id

  # RDS CONFIGURATION
  engine_version    = var.rds_engine_version
  instance_class    = var.rds_instance_class
  allocated_storage = var.rds_allocated_storage
  storage_type      = var.rds_storage_type

  # DATABASE CONFIGURATION
  databases = var.rds_databases

  # SECRETS MANAGER
  database_secret_arns = data.terraform_remote_state.persistent.outputs.database_secret_arns
}

module "elasticache" {
  source = "./modules/elasticache"

  # NETWORKING
  name_prefix                   = var.elasticache_name_prefix
  vpc_id                        = module.network.vpc_id
  private_subnet_ids            = module.network.private_subnet_ids
  eks_cluster_security_group_id = module.eks.cluster_security_group_id

  # ELASTICACHE CONFIGURATION
  engine_version = var.elasticache_engine_version
  node_type      = var.elasticache_node_type
  # Default parameter group intentionally selected.
  # No custom Redis parameters are required.
  # tflint-ignore: aws_elasticache_replication_group_default_parameter_group
  parameter_group_name = var.elasticache_parameter_group_name
  port                 = var.elasticache_port
  redis_secret_arn     = data.terraform_remote_state.persistent.outputs.redis_secret_arn
  credentials_version  = 1
}