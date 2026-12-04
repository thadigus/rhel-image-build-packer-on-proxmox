packer {
  # renovate: datasource=github-releases depName=hashicorp/packer
  required_version = "= 1.16.3"
  required_plugins {
    proxmox = {
      # renovate: datasource=github-releases depName=hashicorp/packer-plugin-proxmox
      version = "= 1.2.4"
      source  = "github.com/hashicorp/proxmox"
    }
  }
}

variable "proxmox_url" {
  type = string
}

variable "proxmox_node" {
  type = string
}

variable "proxmox_user" {
  type = string
}

variable "proxmox_apikey" {
  type      = string
  sensitive = true
}

variable "insecure_skip_tls_verify" {
  type    = bool
  default = true
}

variable "vm_id" {
  type    = number
  default = 999
}

variable "vm_name" {
  type    = string
  default = "rhel-base-image"
}

variable "pool" {
  type    = string
  default = ""
}

variable "bridge" {
  type    = string
  default = "vmbr0"
}

variable "vlan_tag" {
  type    = string
  default = ""
}

variable "storage_pool" {
  type    = string
  default = "local-lvm"
}

variable "rhel_iso_file" {
  type    = string
  default = "local:iso/rhel-10.3-x86_64-dvd.iso"
}

variable "cores" {
  type    = number
  default = 2
}

variable "memory" {
  type    = number
  default = 4096
}

variable "disk_size" {
  type    = string
  default = "20G"
}

variable "ssh_user" {
  type    = string
  default = "packer"
}

variable "ssh_private_key_file" {
  type = string
}

variable "build_key" {
  type = string
}

variable "http_ip" {
  type    = string
  default = ""
}

variable "http_port" {
  type    = number
  default = 0
}

locals {
  # Packer behind NAT (in a container) must hand the installer an address it can reach.
  http_ip = var.http_ip != "" ? var.http_ip : "{{ .HTTPIP }}"
  kickstart = {
    "/ks.cfg" = templatefile("${abspath(path.root)}/anaconda-ks.cfg", {
      ssh_user  = var.ssh_user
      build_key = var.build_key
    })
  }
}

source "proxmox-iso" "rhel" {
  proxmox_url              = var.proxmox_url
  username                 = var.proxmox_user
  token                    = var.proxmox_apikey
  insecure_skip_tls_verify = var.insecure_skip_tls_verify
  node                     = var.proxmox_node

  vm_id   = var.vm_id
  vm_name = var.vm_name
  pool    = var.pool
  os      = "l26"
  bios    = "ovmf"
  machine = "q35"
  efi_config {
    efi_storage_pool  = var.storage_pool
    pre_enrolled_keys = true
    efi_format        = "raw"
    efi_type          = "4m"
  }
  tpm_config {
    tpm_version      = "v2.0"
    tpm_storage_pool = var.storage_pool
  }
  qemu_agent      = true
  cpu_type        = "host"
  cores           = var.cores
  memory          = var.memory
  scsi_controller = "virtio-scsi-pci"
  disks {
    type         = "scsi"
    disk_size    = var.disk_size
    storage_pool = var.storage_pool
    format       = "raw"
  }
  network_adapters {
    bridge   = var.bridge
    vlan_tag = var.vlan_tag
    model    = "virtio"
  }
  cloud_init              = true
  cloud_init_storage_pool = var.storage_pool
  # An unregistered RHEL system has no repositories, so a first-boot upgrade would fail cloud-init.
  cloud_init_disable_upgrade_packages = true

  boot_iso {
    type     = "scsi"
    iso_file = var.rhel_iso_file
    unmount  = true
  }
  http_content  = local.kickstart
  http_port_min = var.http_port != 0 ? var.http_port : 8000
  http_port_max = var.http_port != 0 ? var.http_port : 9000
  boot_command = [
    "<e><bs><down><down><down>",
    "<left>",
    "<spacebar>",
    "inst.ks=http://${local.http_ip}:{{ .HTTPPort }}/ks.cfg",
    "<leftCtrlOn>x<leftCtrlOff>",
  ]

  communicator           = "ssh"
  ssh_username           = var.ssh_user
  ssh_private_key_file   = var.ssh_private_key_file
  ssh_timeout            = "30m"
  ssh_handshake_attempts = 100
}

build {
  sources = ["source.proxmox-iso.rhel"]

  provisioner "shell" {
    execute_command = "sudo sh -eux '{{ .Path }}'"
    inline = [
      # The installer's NetworkManager profile would sit beside the one cloud-init writes for each clone.
      "rm -f /etc/NetworkManager/system-connections/*.nmconnection",
      "cloud-init clean --logs --machine-id --configs all",
      "rm -f /etc/sudoers.d/packer-build ~${var.ssh_user}/.ssh/authorized_keys",
    ]
  }
}
