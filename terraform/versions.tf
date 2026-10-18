terraform {
  required_version = ">= 1.2.0"
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = ">= 6.0.0"
    }
  }
}

# Resource Manager signs in as the person running the job, so no key is configured here.
provider "oci" {
  region = var.region
}
