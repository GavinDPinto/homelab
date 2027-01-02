# 09 — 1Password vaults and SSH key

- **Date:** 2027-01-01
- **Status:** done; how CI logs in is in [11 — CI access](11-ci-access.md)

## Why

- **My own 1Password account**, so I can create vaults. Before this, the homelab secrets were in the personal vault of my WATonomous account. The GitHub Student Developer Pack also gave me 2 years of 1Password for free, which helped me decide.
- **Separate vaults**, to keep the credentials used by my CI workflow apart from the ones only I should use. Giving CI access to only what it needs better protects my other credentials.
- **A homelab-only SSH key**, separate from the one I use for other servers.

## 1. Vaults

| Vault | Who reads it | What's in it |
|---|---|---|
| **HomelabCIPlan** | me and CI, before I approve a run | `homelab-proxmox-plan-token`, `homelab-hcp-ci-plan-token` |
| **HomelabCI** | me and CI, after I approve a run | `homelab-proxmox-terraform-token`, `homelab-ansible-vault`, `homelab-ci-ssh-key`, `homelab-hcp-ci-token` |
| **HomelabMe** | only me | `homelab-hcp-terraform-token`, `homelab-proxmox-exporter-token`, `homelab-ssh-key`, CI's service account tokens (`homelab-sa-ci-plan`, `homelab-sa-ci`), the server's root password, the `terraform@pve` password, a backup of the old Terraform state file |

CI logs in with two 1Password **service accounts**, one per CI vault. Service accounts can't read the built-in Personal vault, so the CI secrets need vaults of their own.

If CI needs something new, it goes in HomelabCI, or in HomelabCIPlan if it's needed before I approve. Everything else goes in HomelabMe.

## 2. Reading secrets

Nothing is stored in this repo. The 1Password CLI (`op`) fetches each secret when it's needed, using a path like `op://<vault>/<item>/<field>`:

| Where | Reads |
|---|---|
| `terraform/.env` (gitignored) | Proxmox token from HomelabCI, HCP Terraform token from HomelabMe |
| [ansible/vault-pass.sh](../ansible/vault-pass.sh) | Ansible Vault password from HomelabCI |

With two 1Password accounts on the laptop, `op` has to use the homelab one.

## 3. SSH key

In WSL:

```bash
ssh-keygen -t ed25519 -f ~/.ssh/id_homelab -C homelab    # new key pair
cp ~/.ssh/id_homelab.pub /mnt/c/Users/<me>/.ssh/         # public half for Windows
ssh-copy-id -i ~/.ssh/id_homelab.pub hl-root             # allow it on the Proxmox host
```

Imported the private key into HomelabMe as an SSH Key item, **homelab-ssh-key**.

The VMs get it from code: cloud-init on first boot ([terraform/vms.tf](../terraform/vms.tf)), then the Ansible `base` role. The role uses `exclusive: true`, so it removes any key that isn't in [ssh-keys/](../ssh-keys/) (mine and CI's).

**1Password SSH agent** (Windows): added this to `%LOCALAPPDATA%\1Password\config\ssh\agent.toml`, because by default it only offers keys from the built-in vault:

```toml
[[ssh-keys]]
item = "homelab-ssh-key"
vault = "HomelabMe"
```

**SSH config** (`~/.ssh/config`) in WSL:

```
Host hl-*
    HostName m710q
    IdentityFile ~/.ssh/id_homelab
    IdentitiesOnly yes

Host hl-root
    User root

Host mon01 svc01
    User gavin
    IdentityFile ~/.ssh/id_homelab
    IdentitiesOnly yes
```

Windows uses the same config with `id_homelab.pub`. The private key stays in 1Password there, and the public file only tells SSH which key to ask for.

### Replacing an old key

Add the new key next to the old one, test it on every machine, switch to it, and only then remove the old one. Keep an `ssh hl-root` session open while removing it.

On the Proxmox host, edit `/root/.ssh/authorized_keys` with `nano` and keep the `root@m710q` line, which Proxmox uses itself. Don't use `sed -i`: the file is a link, and `sed -i` would replace the link with a normal file.

## Check

```bash
ssh-add -l                                                # Windows: should list homelab-ssh-key
for h in hl-root mon01 svc01; do ssh $h hostname; done    # no password prompts
cd terraform && source .env && terraform plan             # secrets load, "No changes"
```

The old key should be refused on all three machines:

```bash
ssh -F /dev/null -i ~/.ssh/id_ed25519 -o IdentitiesOnly=yes root@m710q    # fails, or asks for a password
```

## Problems hit and how I fixed them

None.
