resource "aws_s3_bucket" "terraform_state" {
  #checkov:skip=CKV_AWS_144:Cross-region replication is not required for the single-region academic environment.
  #checkov:skip=CKV2_AWS_62:Terraform state storage does not require event-driven processing or notifications.
  #checkov:skip=CKV_AWS_18:Server access logging is deferred for the temporary academic environment.
  bucket = "togglemaster-terraform-state-rm375819"

  tags = {
    Name    = "togglemaster-terraform-state-rm375819"
    Project = "ToggleMaster-Fase3"
    Purpose = "Terraform State"
  }
}