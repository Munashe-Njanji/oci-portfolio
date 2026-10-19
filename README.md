# oci-portfolio

The infrastructure behind my live projects: one Arm server on Oracle Cloud's Always Free tier, built with Terraform and deployed through OCI Resource Manager.

**Status:** written, not deployed yet. The live link and deployment logs will be added after the first apply.

```mermaid
flowchart LR
  user([Visitor]) -->|HTTPS| caddy
  gh[(GitHub)] -->|pulled every 5 min| vm
  subgraph oci[OCI, Johannesburg]
    subgraph vm[Arm server, Ubuntu 24.04]
      caddy[Caddy] --> site[Status page]
      caddy --> proxy[caching-proxy]
      caddy --> notes[Notes] --> db[(PostgreSQL)]
    end
    vault[Vault] -->|master secret| vm
    vm -->|daily, add only| bucket[(Backup bucket)]
  end
```

## Deploy it

You need an OCI compartment called `portfolio`, a dynamic group called `portfolio-vms` that matches its instances, and a policy that lets the group read secrets ([setup](docs/runbook.md#first-time-setup)). Then, in OCI Cloud Shell:

```bash
git clone https://github.com/Munashe-Njanji/oci-portfolio.git
cd oci-portfolio
./deploy.sh --retry
```

The script shows the plan and waits for a `yes` before it changes anything.

## Decisions worth explaining

- **No cloud keys anywhere.** Resource Manager runs as the signed-in admin, and the server uses its own identity to read its secret and add backups.
- **No secret in Terraform state.** OCI Vault generates the master secret. The server derives each password from it.
- **SSH is closed.** `./deploy.sh --ssh` opens it to one address, and the next normal run closes it.
- **Backups are add-only.** Someone who took over the server could not read, replace or delete existing backups.
- **Paid sizes are rejected.** Variable limits match the Always Free allowance.
- **The server pulls, nothing pushes.** It fetches new versions from GitHub, so no CI system holds access to it.

## More

- [Security controls, mapped to ISO/IEC 27001:2022](docs/security.md), including the gaps
- [What it costs](docs/cost.md)
- [Runbook](docs/runbook.md): setup, updates, restore, troubleshooting
- [`evidence/`](evidence): plan and apply logs with identifiers removed

MIT licensed.
