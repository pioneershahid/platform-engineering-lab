terraform {
  required_version = ">= 1.10.0"

  backend "s3" {
    region                      = "us-east-1"
    use_lockfile                = true
    use_path_style              = true
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_s3_checksum            = true
  }
}

resource "terraform_data" "probe" {
  input = "cloudforge-floci-state-probe"
}

output "state_probe" {
  value = terraform_data.probe.output
}
