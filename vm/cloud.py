"""Talks to OCI as the server itself (instance principal), so no API key is stored.

cloud.py env                  write the app settings, using the master secret from Vault
cloud.py upload FILE NAME     add a file to the backup bucket
"""

import base64
import hashlib
import hmac
import json
import os
import sys
import urllib.request

ROOT = "/opt/portfolio"
ENV_FILE = f"{ROOT}/secrets/env"


def metadata() -> dict:
    request = urllib.request.Request(
        "http://169.254.169.254/opc/v2/instance/metadata/",
        headers={"Authorization": "Bearer Oracle"},
    )
    with urllib.request.urlopen(request, timeout=10) as response:
        return json.load(response)


def signer():
    import oci

    return oci.auth.signers.InstancePrincipalsSecurityTokenSigner()


def derive(master: bytes, purpose: str) -> str:
    """One value per purpose, so leaking one does not reveal the others."""
    return hmac.new(master, purpose.encode(), hashlib.sha256).hexdigest()


def render(master: bytes, domain: str) -> str:
    values = {
        "BASE_DOMAIN": domain,
        "NOTES_DB_PASSWORD": derive(master, "notes-db"),
        "NOTES_METRICS_TOKEN": derive(master, "notes-metrics"),
        "PROXY_ADMIN_TOKEN": derive(master, "proxy-admin"),
    }
    return "".join(f"{key}={value}\n" for key, value in values.items())


def public_domain(configured: str) -> str:
    if configured:
        return configured
    with urllib.request.urlopen("https://api.ipify.org", timeout=10) as response:
        ip = response.read().decode().strip()
    return ip.replace(".", "-") + ".sslip.io"


def write_env() -> None:
    import oci

    meta = metadata()
    client = oci.secrets.SecretsClient({}, signer=signer())
    bundle = client.get_secret_bundle(meta["master_secret_ocid"]).data
    master = base64.b64decode(bundle.secret_bundle_content.content)
    text = render(master, public_domain(meta.get("base_domain", "")))
    descriptor = os.open(ENV_FILE + ".new", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(descriptor, "w") as handle:
        handle.write(text)
    os.replace(ENV_FILE + ".new", ENV_FILE)


def upload(path: str, name: str) -> None:
    import oci

    meta = metadata()
    client = oci.object_storage.ObjectStorageClient({}, signer=signer())
    with open(path, "rb") as handle:
        client.put_object(meta["backup_namespace"], meta["backup_bucket"], name, handle)
    print(f"uploaded {name}")


if __name__ == "__main__":
    if sys.argv[1:] == ["env"]:
        write_env()
    elif len(sys.argv) == 4 and sys.argv[1] == "upload":
        upload(sys.argv[2], sys.argv[3])
    else:
        sys.exit(__doc__)
