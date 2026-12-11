# Infrastructure declarations for Terraform and Proxmox. Changes affect VM and cluster provisioning.
resource "proxmox_download_file" "ubuntu_cloud_image" {
  content_type = "import"
  datastore_id = var.image_storage
  node_name    = var.node_name
  file_name    = "noble-server-cloudimg-amd64.qcow2"
  url          = "https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img"
}

resource "proxmox_virtual_environment_file" "cloud_init" {
  content_type = "snippets"
  datastore_id = var.snippet_storage
  node_name    = var.node_name

  source_raw {
    data = templatefile("${path.module}/cloud-init.yaml.tftpl", {
      hostname        = var.vm_name
      ssh_username    = var.ssh_username
      ssh_public_key  = trimspace(file(pathexpand(var.ssh_public_key_path)))
      k3s_channel     = var.k3s_channel
      k3s_token       = random_password.k3s_token.result
      argocd_version  = var.argocd_version
      gitops_revision = var.gitops_revision
    })
    file_name = "${var.vm_name}-cloud-init.yaml"
  }
}

locals {
  # QEMU reports the loopback interface first; the VM's LAN NIC is second.
  platform_vm_ipv4_address = proxmox_virtual_environment_vm.platform.ipv4_addresses[1][0]
}

resource "random_password" "k3s_token" {
  length  = 48
  special = false
}

resource "proxmox_virtual_environment_vm" "platform" {
  name        = var.vm_name
  description = "Terraform-managed single-node K3s management platform."
  node_name   = var.node_name
  vm_id       = var.vm_id
  tags        = ["terraform", "platform", "k3s"]
  boot_order  = ["scsi0"]

  agent {
    enabled = true

    wait_for_ip {
      ipv4  = true
      cidrs = var.vm_ipv4_cidrs
    }
  }

  cpu {
    cores = var.vm_cores
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = var.vm_memory_mib
  }

  disk {
    datastore_id = var.vm_storage
    import_from  = proxmox_download_file.ubuntu_cloud_image.id
    interface    = "scsi0"
    size         = var.vm_disk_gib
  }

  initialization {
    datastore_id      = var.vm_storage
    user_data_file_id = proxmox_virtual_environment_file.cloud_init.id

    ip_config {
      ipv4 {
        address = var.vm_ipv4_address
        gateway = var.vm_ipv4_gateway
      }
    }
  }

  network_device {
    bridge = var.network_bridge
  }

  operating_system {
    type = "l26"
  }
}

resource "proxmox_virtual_environment_file" "worker_cloud_init" {
  content_type = "snippets"
  datastore_id = var.snippet_storage
  node_name    = var.node_name

  source_raw {
    data = templatefile("${path.module}/worker-cloud-init.yaml.tftpl", {
      hostname       = var.worker_vm_name
      ssh_username   = var.ssh_username
      ssh_public_key = trimspace(file(pathexpand(var.ssh_public_key_path)))
      k3s_channel    = var.k3s_channel
      k3s_token      = random_password.k3s_token.result
      k3s_server_url = "https://${local.platform_vm_ipv4_address}:6443"
    })
    file_name = "${var.worker_vm_name}-cloud-init.yaml"
  }
}

resource "proxmox_virtual_environment_vm" "worker" {
  name        = var.worker_vm_name
  description = "Minimum-resource K3s agent for the platform cluster."
  node_name   = var.node_name
  vm_id       = var.worker_vm_id
  tags        = ["platform", "k3s", "worker"]
  boot_order  = ["scsi0"]

  agent {
    enabled = true

    wait_for_ip {
      disabled = true
    }
  }

  cpu {
    cores = var.worker_vm_cores
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = var.worker_vm_memory_mib
  }

  disk {
    datastore_id = var.vm_storage
    import_from  = proxmox_download_file.ubuntu_cloud_image.id
    interface    = "scsi0"
    size         = var.worker_vm_disk_gib
  }

  initialization {
    datastore_id      = var.vm_storage
    user_data_file_id = proxmox_virtual_environment_file.worker_cloud_init.id

    ip_config {
      ipv4 {
        address = "dhcp"
      }
    }
  }

  network_device {
    bridge = var.network_bridge
  }

  operating_system {
    type = "l26"
  }
}
