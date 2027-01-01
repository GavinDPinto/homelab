# 10 — Provisioner container

- **Date:** 2027-01-01
- **Status:** done

## Why

With GitHub Actions CI/CD workflows, a provisioner container allows Terraform and Ansible to be run from any of GitHub's runners. Having them only on my laptop would work if I was the only one running these commands.

## What's in it

One image with every tool at a fixed version, so CI and I always use the same ones:

| Tool | Version | Set in |
|---|---|---|
| Terraform | 1.17.3 | [Dockerfile](../provisioner/Dockerfile) |
| 1Password CLI (`op`) | 2.43.0 | [Dockerfile](../provisioner/Dockerfile) |
| Ansible | 14.7.0 (core 2.21.7) | [requirements.txt](../provisioner/requirements.txt) |
| ansible-lint | 26.11.1 | [requirements.txt](../provisioner/requirements.txt) |

| File | What it does |
|---|---|
| `provisioner/Dockerfile` | the recipe for building the image |
| `provisioner/requirements.txt` | the Python tools to install |
| `provisioner/compose.yml` | how to run it: shares the repo and the homelab SSH key, and passes the secrets in |
| `.github/workflows/provisioner.yml` | builds and tests the image on PRs, and publishes it to GitHub Container Registry after a merge to `main` |

**No secrets are in the image.** It gets them from the terminal that starts it, and they're gone when it stops. Only the homelab SSH key is shared with it, read-only.

## Use it

Build it the first time, and again after changing anything in `provisioner/`:

```bash
docker compose -f provisioner/compose.yml build
```

Then, from the repo folder in WSL:

```bash
source terraform/.env                                        # load the secrets from 1Password
docker compose -f provisioner/compose.yml run --rm provisioner    # open a shell in the container
```

`--rm` deletes the container when I leave it with `exit`. The repo is shared, not copied, so file changes stay.

`terraform/.env` needs one extra line for this, because the container can't use my laptop's 1Password login:

```bash
export HOMELAB_VAULT_PASSWORD="$(op read 'op://HomelabCI/homelab-ansible-vault/password')"
```

[ansible/vault-pass.sh](../ansible/vault-pass.sh) uses that variable if it's set, and asks 1Password if not, so Ansible still works outside the container too.

## Check

Inside the container:

```bash
cd /homelab/terraform && terraform init && terraform plan
cd /homelab/ansible && ansible-playbook site.yml --check --diff
```

Got "No changes" from Terraform, and `failed=0` on both VMs from Ansible. `--check` is a dry run: it shows what would change without changing it.

- Don't share the full `--diff` output, since it can include passwords from config files.
- `--check` always shows "changed" for Tailscale's signing key. It doesn't download files in check mode, so it can't compare them.

- [x] Image published to GitHub Container Registry after the merge. It's public, so it downloads without a login.

## Problems hit and how I fixed them

| Problem | Fix |
|---|---|
| `terraform init` in the container failed with `Required token could not be found`. The secrets weren't loaded in the terminal that started it. | `exit`, run `source terraform/.env`, and start the container again from the same terminal. Didn't run `terraform login` like the error suggests, because it saves the token in plain text. |
| `--check` skips `command` tasks, but later tasks need the output of the ones that read Tailscale's status. | Added `check_mode: false` to those three tasks, so they always run. They only read. |
| The first publish failed with `error from registry: denied`, even though the login worked and all the layers uploaded. Probably because both tags were pushed at the same moment, before the package existed (a guess, the log doesn't say). | Re-ran the failed job. The package existed by then, and it worked. |
