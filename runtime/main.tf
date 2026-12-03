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

  cluster_name        = var.eks_cluster_name
  cluster_version     = var.eks_cluster_version
  cluster_role_arn    = module.iam.eks_cluster_role_arn
  private_subnet_ids  = module.network.private_subnet_ids
  public_access_cidrs = var.eks_public_access_cidrs

  depends_on = [
    module.network,
    module.iam
  ]
}