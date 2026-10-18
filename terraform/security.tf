resource "oci_kms_vault" "main" {
  compartment_id = var.compartment_ocid
  display_name   = "portfolio-vault"
  vault_type     = "DEFAULT"
}

resource "oci_kms_key" "main" {
  compartment_id      = var.compartment_ocid
  display_name        = "portfolio-key"
  management_endpoint = oci_kms_vault.main.management_endpoint
  protection_mode     = "SOFTWARE"
  key_shape {
    algorithm = "AES"
    length    = 32
  }
}

# OCI generates this value itself, so it never appears in Terraform code or state.
# The server derives the database password and admin tokens from it.
resource "oci_vault_secret" "app_master" {
  compartment_id         = var.compartment_ocid
  vault_id               = oci_kms_vault.main.id
  key_id                 = oci_kms_key.main.id
  secret_name            = "portfolio-app-master"
  enable_auto_generation = true
  secret_generation_context {
    generation_type     = "PASSPHRASE"
    generation_template = "SECRETS_DEFAULT_PASSWORD"
    passphrase_length   = 32
  }
}

data "oci_objectstorage_namespace" "main" {
  compartment_id = var.compartment_ocid
}

resource "oci_objectstorage_bucket" "backups" {
  compartment_id = var.compartment_ocid
  namespace      = data.oci_objectstorage_namespace.main.namespace
  name           = "portfolio-backups"
  access_type    = "NoPublicAccess"
  versioning     = "Enabled"
}

# The server can add backups but cannot read, replace or delete them.
resource "oci_identity_policy" "backup_writer" {
  compartment_id = var.compartment_ocid
  name           = "portfolio-backup-writer"
  description    = "Lets the server add backups to one bucket"
  statements = [
    "Allow dynamic-group portfolio-vms to manage objects in compartment id ${var.compartment_ocid} where all {target.bucket.name = '${oci_objectstorage_bucket.backups.name}', request.permission = 'OBJECT_CREATE'}",
  ]
}
