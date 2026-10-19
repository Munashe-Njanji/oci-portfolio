# Runbook

## First-time setup

1. Create a compartment called `portfolio` under the root.
2. In the Default domain, create a dynamic group called `portfolio-vms`:
   `ALL {instance.compartment.id = 'COMPARTMENT_OCID'}`
3. In the root compartment, create a policy:
   `Allow dynamic-group portfolio-vms to read secret-family in compartment portfolio`
4. In Cloud Shell, create an SSH key: `ssh-keygen -t ed25519 -f ~/.ssh/portfolio`
5. Run `./deploy.sh --retry`.

## Turn on the notes app

Its repo is private, so the server needs read access to that one repo.

1. Open `/deploy-key.txt` on the status page. It is a public key, so it is safe to show.
2. In the notes repo on GitHub: Settings → Deploy keys → Add. Paste it and leave **Allow write access** off.

The app starts at the next check, within about 5 minutes plus build time.

## Update an app

Push to its default branch.

## Use a real domain

Create DNS A records for `example.com`, `proxy.example.com` and `notes.example.com` pointing to the server, then run `BASE_DOMAIN=example.com ./deploy.sh`. Set it on every later run too.

## Look inside the server

```bash
./deploy.sh --ssh
ssh -i ~/.ssh/portfolio ubuntu@PUBLIC_IP
sudo journalctl -u portfolio-sync -n 50     # updates and builds
sudo docker ps
sudo cloud-init status --long               # first boot
./deploy.sh                                 # back in Cloud Shell: closes SSH again
```

## Restore the notes database

The server cannot read backups by design. An admin does this.

```bash
# Cloud Shell
oci os object list -bn portfolio-backups --prefix notes/ --query 'data[].name'
oci os object get -bn portfolio-backups --name NAME --file notes.dump
scp -i ~/.ssh/portfolio notes.dump ubuntu@PUBLIC_IP:

# Server
sudo docker stop portfolio-notes-1
sudo docker exec -i portfolio-notes-db-1 pg_restore -U notes -d notes --clean --if-exists < notes.dump
sudo docker start portfolio-notes-1
```

## Common problems

| Problem | What to do |
| --- | --- |
| `Out of host capacity` | Oracle has no free Arm servers right now. Run `./deploy.sh --retry` |
| Apply cannot find `portfolio-vms` | Create the dynamic group in the Default domain |
| Site does not load after 15 minutes | Check `journalctl -u portfolio-sync` |
| Certificate errors on `sslip.io` names | The shared name may have hit an issuer's limit. Use a real domain |
