terraform {
  backend "s3" {
    bucket       = "togglemaster-terraform-state-rm375819"
    key          = "runtime/terraform.tfstate"
    region       = "us-east-2"
    encrypt      = true
    use_lockfile = true
  }
}