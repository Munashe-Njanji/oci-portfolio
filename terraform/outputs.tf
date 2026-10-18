locals {
  auto_domain = "${replace(oci_core_instance.app.public_ip, ".", "-")}.sslip.io"
  domain      = var.base_domain != "" ? var.base_domain : local.auto_domain
}

output "public_ip" { value = oci_core_instance.app.public_ip }
output "status_page" { value = "https://${local.domain}" }
output "caching_proxy" { value = "https://proxy.${local.domain}/products/1" }
output "notes" { value = "https://notes.${local.domain}" }
