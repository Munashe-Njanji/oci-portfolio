# Security controls

How this project's design relates to ISO/IEC 27001:2022 Annex A. It is a personal project, not a certified or audited system.

| Control | What is done | Where |
| --- | --- | --- |
| 5.15 Access control | The server's identity can read secrets in one compartment and add objects to one bucket | `terraform/security.tf` |
| 5.17 Authentication information | The master secret is generated in Vault. App passwords are derived from it and kept in a root-only file | `vm/cloud.py` |
| 5.23 Cloud services | Resources live in one compartment and sizes are capped in code | `terraform/variables.tf` |
| 8.9 Configuration management | Cloud resources and server setup are defined in this repo | whole repo |
| 8.13 Backup | Daily database dump, checked for readability, then stored off the server | `vm/backup.sh` |
| 8.20 Network security | Only ports 80 and 443 are open. SSH opens to one address when needed | `terraform/network.tf` |
| 8.22 Segregation of networks | The database is on an internal network that only the notes app can join | `vm/compose.yml` |
| 8.24 Cryptography | HTTPS with automatic certificates and HSTS | `vm/Caddyfile` |
| 8.32 Change management | Every cloud change shows a plan and needs approval | `deploy.sh` |

Also in place: containers cannot reach the instance metadata service, which would otherwise hand the server's identity to a compromised app.

## Known gaps

- **GitHub is trusted.** The server runs what is on the default branches, so whoever controls the GitHub account controls the server. MFA on GitHub matters here.
- **App updates skip approval.** A push to an app goes live within minutes. Only cloud changes need a `yes`.
- **One server, one region.** If it fails, the apps are down until it is rebuilt.
- **Base images follow major versions**, not fixed digests.
- **No alerting.** The status page shows an outage but does not notify anyone.
- **Logs stay on the server** and are not shipped anywhere.
- **Restores are manual** and must be practised to be trusted.
