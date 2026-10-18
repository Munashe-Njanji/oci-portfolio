variable "tenancy_ocid" { type = string }
variable "compartment_ocid" { type = string }

variable "region" {
  type    = string
  default = "af-johannesburg-1"
}

variable "ssh_public_key" {
  type        = string
  description = "Public half of the admin SSH key."
}

variable "admin_cidr" {
  type        = string
  default     = ""
  description = "One address (x.x.x.x/32) allowed to reach SSH. Empty keeps port 22 closed."
  validation {
    condition     = var.admin_cidr == "" || can(regex("^[0-9.]+/32$", var.admin_cidr))
    error_message = "Use a single address such as 203.0.113.7/32, or leave it empty."
  }
}

variable "base_domain" {
  type        = string
  default     = ""
  description = "Domain for the apps. Empty uses a free sslip.io name built from the public IP."
}

variable "infra_repo" {
  type    = string
  default = "https://github.com/Munashe-Njanji/oci-portfolio.git"
}

# The limits below are the Always Free allowance, so a typo cannot create a paid server.
variable "ocpus" {
  type    = number
  default = 1
  validation {
    condition     = var.ocpus >= 1 && var.ocpus <= 2
    error_message = "Always Free covers at most 2 Arm OCPUs."
  }
}

variable "memory_gb" {
  type    = number
  default = 6
  validation {
    condition     = var.memory_gb >= 4 && var.memory_gb <= 12
    error_message = "Use 4 to 12 GB. Always Free covers at most 12 GB."
  }
}

variable "boot_volume_gb" {
  type    = number
  default = 50
  validation {
    condition     = var.boot_volume_gb >= 50 && var.boot_volume_gb <= 200
    error_message = "Use 50 to 200 GB. Always Free covers at most 200 GB."
  }
}
