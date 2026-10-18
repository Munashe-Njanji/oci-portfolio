resource "oci_core_vcn" "main" {
  compartment_id = var.compartment_ocid
  display_name   = "portfolio-vcn"
  cidr_blocks    = ["10.20.0.0/16"]
  dns_label      = "portfolio"
}

resource "oci_core_internet_gateway" "main" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  display_name   = "portfolio-igw"
}

resource "oci_core_route_table" "public" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  display_name   = "portfolio-public-routes"
  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_internet_gateway.main.id
  }
}

# Replaces Oracle's default list, which opens SSH to the internet.
# It allows only the ICMP message needed for path MTU discovery.
resource "oci_core_security_list" "minimal" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  display_name   = "portfolio-minimal"
  ingress_security_rules {
    protocol = "1"
    source   = "0.0.0.0/0"
    icmp_options {
      type = 3
      code = 4
    }
  }
}

resource "oci_core_subnet" "public" {
  compartment_id    = var.compartment_ocid
  vcn_id            = oci_core_vcn.main.id
  display_name      = "portfolio-public"
  cidr_block        = "10.20.1.0/24"
  dns_label         = "public"
  route_table_id    = oci_core_route_table.public.id
  security_list_ids = [oci_core_security_list.minimal.id]
}

resource "oci_core_network_security_group" "web" {
  compartment_id = var.compartment_ocid
  vcn_id         = oci_core_vcn.main.id
  display_name   = "portfolio-web"
}

resource "oci_core_network_security_group_security_rule" "web_in" {
  for_each                  = toset(["80", "443"])
  network_security_group_id = oci_core_network_security_group.web.id
  description               = "Public web traffic on port ${each.key}"
  direction                 = "INGRESS"
  protocol                  = "6"
  source                    = "0.0.0.0/0"
  source_type               = "CIDR_BLOCK"
  tcp_options {
    destination_port_range {
      min = tonumber(each.key)
      max = tonumber(each.key)
    }
  }
}

resource "oci_core_network_security_group_security_rule" "ssh_in" {
  count                     = var.admin_cidr == "" ? 0 : 1
  network_security_group_id = oci_core_network_security_group.web.id
  description               = "Temporary SSH from one admin address"
  direction                 = "INGRESS"
  protocol                  = "6"
  source                    = var.admin_cidr
  source_type               = "CIDR_BLOCK"
  tcp_options {
    destination_port_range {
      min = 22
      max = 22
    }
  }
}

resource "oci_core_network_security_group_security_rule" "all_out" {
  network_security_group_id = oci_core_network_security_group.web.id
  description               = "Outbound: updates, GitHub, certificates, OCI APIs"
  direction                 = "EGRESS"
  protocol                  = "all"
  destination               = "0.0.0.0/0"
  destination_type          = "CIDR_BLOCK"
}
