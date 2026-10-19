#!/usr/bin/env bash
# Runs the Terraform through OCI Resource Manager. Use it in OCI Cloud Shell.
#
#   ./deploy.sh            plan, show the changes, ask, then apply
#   ./deploy.sh --retry    same, and keep trying while Oracle has no free Arm capacity
#   ./deploy.sh --ssh      same, and open SSH to this Cloud Shell only (run again without it to close)
#   ./deploy.sh --outputs  show the addresses of the running apps
#   ./deploy.sh --destroy  delete everything this repo created
#
# Optional: BASE_DOMAIN=example.com OCPUS=2 MEMORY_GB=12 ./deploy.sh
set -euo pipefail
cd "$(dirname "$0")"

mode=apply retry=no ssh=no
for arg in "$@"; do
  case $arg in
    --retry) retry=yes ;;
    --ssh) ssh=yes ;;
    --outputs) mode=outputs ;;
    --destroy) mode=destroy ;;
    *) sed -n '2,11p' "$0"; exit 1 ;;
  esac
done

die() { echo "Error: $*" >&2; exit 1; }
rm_() { # Waits and tries again when Oracle limits the request rate.
  local try out err
  err=$(mktemp)
  for try in 1 2 3 4 5 6 7 8 9 10; do
    if out=$(oci resource-manager "$@" 2> "$err"); then
      rm -f "$err"
      printf '%s\n' "$out"
      return 0
    fi
    grep -q TooManyRequests "$err" || break
    echo "Oracle asked us to slow down. Waiting 1 minute (try $try of 10)." >&2
    sleep 60
  done
  cat "$err" >&2
  rm -f "$err"
  return 1
}
redact() { sed -E 's/ocid1\.[a-z0-9._-]+/ocid1.REDACTED/g; s/ssh-(ed25519|rsa) [A-Za-z0-9+\/=]+/ssh-REDACTED/g; s/[0-9]{1,3}(\.[0-9]{1,3}){3}\/32/ADMIN_IP/g; s/(namespace"? *= *)"[^"]*"/\1"REDACTED"/g'; }

tenancy=${OCI_TENANCY:-}
[ -n "$tenancy" ] || die "OCI_TENANCY is not set. Run this in OCI Cloud Shell."
region=${OCI_REGION:-af-johannesburg-1}
compartment=$(oci iam compartment list --all --name portifolio --lifecycle-state ACTIVE | jq -r '.data[0].id // empty')
[ -n "$compartment" ] || die "No compartment called 'portifolio'. Create it first."
stack=$(rm_ stack list --all --compartment-id "$compartment" --display-name portifolio --lifecycle-state ACTIVE | jq -r '.data[0].id // empty')

outputs() { rm_ stack get-stack-tf-state --stack-id "$stack" --file - | jq -r '.outputs | to_entries[] | "\(.key): \(.value.value)"'; }

run_job() { # kind, extra options... ; sets $job and $state
  local kind=$1; shift
  job=$(rm_ job "create-$kind-job" --stack-id "$stack" "$@" | jq -r .data.id)
  echo "Running $kind..."
  while :; do
    state=$(rm_ job get --job-id "$job" | jq -r '.data."lifecycle-state"')
    case $state in SUCCEEDED | FAILED | CANCELED) break ;; esac
    sleep 20
  done
  rm_ job get-job-logs-content --job-id "$job" > "$work/raw"
  jq -er .data "$work/raw" > "$work/$kind.log" 2>/dev/null || cp "$work/raw" "$work/$kind.log"
}

confirm() {
  local answer
  read -r -p "$1 Type yes to continue: " answer
  [ "$answer" = yes ] || die "Stopped. Nothing was changed."
}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

if [ "$mode" != apply ]; then
  [ -n "$stack" ] || die "Nothing has been deployed yet."
  if [ "$mode" = outputs ]; then outputs; exit; fi
  confirm "This deletes the server, its database and the network. Backups block this until the bucket is emptied."
  run_job destroy --execution-plan-strategy AUTO_APPROVED
  tail -n 15 "$work/destroy.log"
  [ "$state" = SUCCEEDED ] || die "Destroy $state."
  exit
fi

groups=$(oci iam dynamic-group list --all --name portifolio-vms 2>/dev/null | jq -r '.data[0].id // empty' || true)
[ -n "$groups" ] || echo "Warning: could not find the dynamic group 'portifolio-vms'. The apply will fail without it."
[ -f ~/.ssh/portifolio.pub ] || die "No SSH key. Run: ssh-keygen -t ed25519 -f ~/.ssh/portifolio"
admin_cidr=
if [ "$ssh" = yes ]; then admin_cidr="$(curl -fsS https://api.ipify.org)/32"; fi

jq -n --arg t "$tenancy" --arg c "$compartment" --arg r "$region" --arg k "$(cat ~/.ssh/portifolio.pub)" \
  --arg a "$admin_cidr" --arg d "${BASE_DOMAIN:-}" --arg o "${OCPUS:-1}" --arg m "${MEMORY_GB:-6}" \
  '{tenancy_ocid: $t, compartment_ocid: $c, region: $r, ssh_public_key: $k, admin_cidr: $a,
    base_domain: $d, ocpus: $o, memory_gb: $m}' > "$work/vars.json"
(cd terraform && zip -q "$work/stack.zip" ./*.tf cloud-init.yaml)

if [ -z "$stack" ]; then
  stack=$(rm_ stack create --compartment-id "$compartment" --display-name portifolio --terraform-version 1.5.x \
    --config-source "$work/stack.zip" --variables "file://$work/vars.json" | jq -r .data.id)
else
  rm_ stack update --stack-id "$stack" --force \
    --config-source "$work/stack.zip" --variables "file://$work/vars.json" > /dev/null
fi

approved=no
while :; do
  run_job plan
  if [ "$state" != SUCCEEDED ]; then tail -n 30 "$work/plan.log" | redact; die "Plan $state. Send the lines above."; fi
  redact < "$work/plan.log" > evidence/plan.log
  if [ "$approved" = no ]; then
    grep -E '^(.*# .* (will|must) be|.*Plan:|.*No changes)' "$work/plan.log" | redact || true
    confirm "Full plan: evidence/plan.log."
    approved=yes
  fi
  run_job apply --execution-plan-strategy FROM_PLAN_JOB_ID --execution-plan-job-id "$job"
  redact < "$work/apply.log" > evidence/apply.log
  [ "$state" = SUCCEEDED ] && break
  if [ "$retry" = yes ] && grep -qiE 'out of (host )?capacity' "$work/apply.log"; then
    echo "No free Arm capacity right now. Trying again in 5 minutes. Ctrl+C stops."
    sleep 300
    continue
  fi
  tail -n 30 evidence/apply.log
  die "Apply $state. Send the lines above."
done

echo
echo "Done. The server needs about 10 minutes to build the apps."
outputs
