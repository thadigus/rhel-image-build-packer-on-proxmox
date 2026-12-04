# RHEL Base Image Build with HashiCorp Packer

> [!NOTE]
> **Canonical source:** This repository lives on our self-hosted (not public) Forgejo instance at **`git.turnerservices.cloud`**. Public mirrors on **GitHub**, **GitLab**, and **Codeberg** are **read-only**.

This is a fully automated installation of Red Hat Enterprise Linux (RHEL) for Proxmox hypervisor hosts, using HashiCorp Packer. This will install, configure and save to template a VM with RHEL installed and ready to be cloned and used. Most of the template level configuration is done through the sensitive vars file which must be copied. The post-clone RHEL OS configuration relies heavily on the cloud-init drive.

The installation defaults to Secure Boot enabled, UEFI installs, and secure user provisioning. The OS is installed with a throwaway SSH key, and the build user has no password. The SSH key is cleared after installation. Therefore Proxmox's cloud-init drive feature must be used to provision users and settings once the machine has been cloned. At the end of the build process, the `packer` provisioning user is de-privileged, and the authorized key is deleted; fully neutralizing the provisioning process for security.

## Packer Configuration

A Proxmox API token is required, and the RHEL DVD ISO must be uploaded to a Proxmox storage by hand, since Red Hat requires a login to download it. Point `rhel_iso_file` at it in the secure vars file. We have employed a Renovate config to try to keep Packer and the Proxmox plugin at their latest releases.

### Requirements

The machine running Packer must be accessible by the VM that is being installed against. This is required to deliver the auto-install resources such as the kickstart file. The machine running Packer must also have line of sight to the Proxmox API. It is not recommended to run Packer behind a NAT. If you have to, then you need to set the IP and port in the secure vars file below.

- **Packer Version:** exactly the version in `required_version` in the `rhel-base-install.pkr.hcl` file
- **Other Packages:** `ssh-keygen`
- **RHEL ISO:** the full DVD ISO, since the boot ISO carries no packages

### Sample Secure Vars

```hcl
// Copy in rhel-packer-install-sensitive.auto.pkrvars.hcl, or set as Packer environment variables.
proxmox_url    = "https://pve.example.cloud:8006/api2/json"
proxmox_user   = "packer@pve!build"
proxmox_apikey = "00000000-0000-0000-0000-000000000000"
proxmox_node   = "pve1"

storage_pool  = "local-lvm"
rhel_iso_file = "local:iso/rhel-10.3-x86_64-dvd.iso"
vlan_tag      = ""

// Optional overrides, shown with their defaults.
// insecure_skip_tls_verify = true
// vm_id                    = 999
// vm_name                  = "rhel-base-image"
// bridge                   = "vmbr0"
// cores                    = 2
// memory                   = 4096
// disk_size                = "20G"
// ssh_user                 = "packer"

// Optional, the Proxmox resource pool to create the VM in.
// pool = "templates"

// Optional, specify the address and port the installer can reach it on.
// http_ip   = "192.0.2.10"
// http_port = 8100
```

A sample kickstart file can be found at `anaconda-ks.cfg` in this repo.

### Script for Packer Build processes

A build script has been included, which will automatically generate a throwaway SSH key, run `packer init` and then `packer build -force` with any extra Packer arguments provided. Note that `-force` is used in order to replace an existing VM or template with the same VM ID or name. This is done purposefully to allow automation to run the build routinely so you always have an up to date template.

```shell
./rhel-packer-build.sh [packer build options]
```

### AI Disclosure

This project is written with the help of a hosted AI coding agent. While AI writes much of the code, all comments and documentation are written by me. I use natural language to prescribe code implementations, review every change before it merges, and use search enabled models to research better solutions where possible. It is my goal to responsibly use and disclose the use of LLMs in projects that I make available to the community.
