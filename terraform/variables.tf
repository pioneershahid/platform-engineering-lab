# Input schema for Terraform. Changes affect accepted provisioning parameters and defaults.
variable "node_name" {
  description = "Proxmox node that will host the platform VM."
  type        = string
  default     = "VFIEVOX3"
}

variable "vm_id" {
  description = "Proxmox VM ID for the platform control plane."
  type        = number
  default     = 900
}

variable "vm_name" {
  description = "Hostname and name of the platform control-plane VM."
  type        = string
  default     = "platform-control-plane"
}

variable "vm_cores" {
  description = "Number of virtual CPU cores."
  type        = number
  default     = 4
}

variable "vm_memory_mib" {
  description = "VM memory in MiB."
  type        = number
  default     = 12288
}

variable "vm_disk_gib" {
  description = "VM boot disk size in GiB."
  type        = number
  default     = 60
}

variable "vm_storage" {
  description = "Proxmox storage for the VM disk."
  type        = string
  default     = "local-lvm"
}

variable "image_storage" {
  description = "Directory-backed Proxmox storage for the downloaded Ubuntu cloud image."
  type        = string
  default     = "local"
}

variable "snippet_storage" {
  description = "Directory-backed Proxmox storage with Snippets enabled."
  type        = string
  default     = "mypool-backup"
}

variable "network_bridge" {
  description = "Proxmox bridge for the VM network interface."
  type        = string
  default     = "vmbr0"
}

variable "vm_ipv4_address" {
  description = "VM IPv4 address in CIDR notation, or dhcp."
  type        = string
  default     = "dhcp"
}

variable "vm_ipv4_gateway" {
  description = "IPv4 gateway for static VM networking; unused with DHCP."
  type        = string
  default     = null
  nullable    = true
}

variable "vm_ipv4_cidrs" {
  description = "IPv4 CIDRs used by the QEMU guest agent to identify the LAN address."
  type        = set(string)
  default     = ["192.168.1.0/24"]
}

variable "worker_vm_id" {
  description = "Proxmox VM ID for the K3s agent."
  type        = number
  default     = 901
}

variable "worker_vm_name" {
  description = "Name of the K3s agent VM."
  type        = string
  default     = "platform-worker-1"
}

variable "worker_vm_cores" {
  description = "Virtual CPU cores for the minimum K3s agent VM."
  type        = number
  default     = 2
}

variable "worker_vm_memory_mib" {
  description = "Memory in MiB for the minimum K3s agent VM."
  type        = number
  default     = 2048
}

variable "worker_vm_disk_gib" {
  description = "Boot disk size in GiB for the K3s agent VM."
  type        = number
  default     = 30
}

variable "ssh_public_key_path" {
  description = "Path to the SSH public key authorized for the Ubuntu VM."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "ssh_username" {
  description = "Ubuntu user created for SSH access to the platform VM."
  type        = string
  default     = "ubuntu"
}

variable "k3s_channel" {
  description = "K3s release channel installed by cloud-init."
  type        = string
  default     = "stable"

  validation {
    condition     = contains(["stable", "latest", "testing"], var.k3s_channel) || can(regex("^v[0-9]+\\.[0-9]+\\.[0-9]+\\+k3s[0-9]+$", var.k3s_channel))
    error_message = "Use stable, latest, testing, or a full K3s version such as v1.32.0+k3s1."
  }
}

variable "argocd_version" {
  description = "Pinned Argo CD release installed by the K3s server bootstrap."
  type        = string
  default     = "v3.6.4"

  validation {
    condition     = can(regex("^v[0-9]+\\.[0-9]+\\.[0-9]+$", var.argocd_version))
    error_message = "Use an Argo CD release tag such as v3.6.4."
  }
}

variable "gitops_revision" {
  description = "Git revision containing the Argo CD root Application."
  type        = string
  default     = "main"

  validation {
    condition     = can(regex("^[A-Za-z0-9._/-]+$", var.gitops_revision))
    error_message = "The Git revision may contain only letters, digits, dot, underscore, hyphen, and slash."
  }
}
