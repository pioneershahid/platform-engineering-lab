# Provider and CLI constraints for Terraform. Changes affect which tool and provider versions initialize the lab.
terraform {
  required_version = ">= 1.6.0"

  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "~> 0.125.1"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.7.2"
    }
  }
}

provider "proxmox" {
  ssh {
    agent    = true
    username = "root"
  }
}
