data "terraform_remote_state" "persistent" {
  backend = "s3"

  config = {
    bucket = "togglemaster-terraform-state-rm375819"
    key    = "persistent/terraform.tfstate"
    region = "us-east-2"
  }
}