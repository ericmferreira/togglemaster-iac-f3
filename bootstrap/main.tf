resource "aws_s3_bucket" "terraform_state" {
  bucket = "togglemaster-terraform-state-rm375819"

  tags = {
    Name    = "togglemaster-terraform-state-rm375819"
    Project = "ToggleMaster-Fase3"
    Purpose = "Terraform State"
  }
}