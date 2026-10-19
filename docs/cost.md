# Cost

Target: 0 per month. Limits are from Oracle's Always Free page, checked on 22 December 2026.

| Resource | Used here | Always Free limit |
| --- | --- | --- |
| Arm compute | 1 OCPU, 6 GB | 2 OCPUs, 12 GB |
| Disk | 50 GB | 200 GB |
| Object storage | Small daily dumps | 20 GB |
| Outbound traffic | Low | 10 TB a month |
| Networks (VCN) | 1 | 2 |

The vault uses a software-protected key in a shared vault, not a paid private vault.

**Why not use the full allowance?** Oracle may reclaim a free Arm server when CPU, network and memory use all stay under 20% for 7 days. A smaller server is easier to keep above that memory line, and leaves room for a second one. It can grow later with `OCPUS=2 MEMORY_GB=12 ./deploy.sh`.
