module "network" {
  source = "./modules/network"

  vpc_cidr = var.vpc_cidr
  subnets  = var.subnets
}

module "iam" {
  source = "./modules/iam"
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

  depends_on = [
    module.network,
    module.iam
  ]
}