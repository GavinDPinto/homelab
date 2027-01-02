# 12 — Checks on pull requests

- **Date:** 2027-01-02
- **Status:** done

## Why

- **Check every PR in CI, not just on my laptop.** On my laptop I have to remember to run the checks, while CI does it every time. I see what will change before it's merged, and the result stays with the PR. CI also starts from a clean copy, so it catches things that only work on my laptop.
- **The Ansible dry run waits for my approval, `plan` doesn't.** `plan`'s Proxmox login is read-only. The dry run changes nothing, but it needs root on the VMs and the Ansible Vault password, so its login could change things. Approving gives me a chance to read the code first.
- **Protect `main`, even though I work alone.** It stops me from merging something broken or pushing to `main` by accident. Merging will also start a deployment later, so whatever is on `main` has to have passed the checks. It's good practice for working on a team too.
- **Hide IPs and similar details in the logs.** The repo is public, so anyone can read them. IPs, MAC addresses and my tailnet name show strangers how my network is laid out. They aren't passwords, but there's no reason to share them. It's the same rule the repo itself follows.

## The checks

[.github/workflows/checks.yml](../.github/workflows/checks.yml) runs on every PR to `main`:

| Check | Runs when | What it does | Access |
|---|---|---|---|
| `lint` | always | Terraform formatting and validation, Ansible syntax check, `ansible-lint` | none |
| `plan` | the PR touches Terraform | `terraform plan` | read-only, see [11 — CI access](11-ci-access.md) |
| `dry-run` | the PR touches Ansible, **after I approve** | `ansible-playbook --check --diff` | SSH to the VMs |

- Changes to `ci/`, `ssh-keys/` or `.github/` run all three.
- Docs-only PRs only get `lint`, so they don't ask for approval.
- PRs from forks only get `lint` too, and only after I approve the run.

Each check runs a script inside the [provisioner container](10-provisioner.md):

| File | What it does |
|---|---|
| [ci/lint.sh](../ci/lint.sh) | the checks that need no secrets |
| [ci/plan.sh](../ci/plan.sh) | gets the read-only tokens from 1Password, then plans |
| [ci/dry-run.sh](../ci/dry-run.sh) | gets CI's SSH key and the Ansible Vault password from 1Password, then does the dry run |
| [ci/hide-private.sh](../ci/hide-private.sh) | replaces IPs, MAC addresses, emails and the tailnet name in the output |
| [ansible/inventory-ci.ini](../ansible/inventory-ci.ini) | lists the VMs by their Tailscale names, so there are no IPs in the repo |
| [ansible/.ansible-lint](../ansible/.ansible-lint) | which lint rules to use |

Ansible tasks that handle passwords use `no_log: true`, which hides their output completely. Any new task like that needs it too.

## Approving a dry run

1. Read the PR's changes first. Approving lets that PR's code use a login that can change the VMs.
2. Open the run from the PR, then *Review deployments → `production` → Approve and deploy*. Despite the name, nothing is deployed.

Every new push to the PR needs a new approval.

## Protecting `main` (GitHub website)

*Settings → Rules → Rulesets → New branch ruleset*:

| Setting | Value |
|---|---|
| Name | `protect-main` |
| Enforcement status | Active |
| Bypass list | empty, so it applies to me too |
| Target branches | Include default branch |
| Restrict deletions, Block force pushes | on |
| Require a pull request before merging | on, with 0 approvals, since GitHub doesn't let me approve my own PR |
| Require status checks to pass | `lint`, `plan` and `dry-run` |

- GitHub only lists the checks here after they've run once.
- Skipped checks count as passed.
- If the homelab is offline, `plan` and `dry-run` fail and block the merge. In an emergency, set the rule to Disabled for a moment.

## Inventory for my laptop

Terraform used to write `ansible/inventory.ini` itself. Now the inventory is a hidden Terraform output, and this saves it to the file (also gitignored):

```bash
cd terraform && source .env
terraform output -raw ansible_inventory > ../ansible/inventory.ini
```

Needed after adding a VM. After moving to another network, run `terraform apply` first to pick up the new IPs.

## When adding a VM

- Add it to `ansible/inventory-ci.ini`.
- In `checks.yml`, add it to the dry run's `ping` list and give it its own `--add-host` line.
- Run the playbook from my laptop the first time, because the VM isn't on Tailscale yet.

## Run the checks on my laptop

From the repo folder, the same way CI does:

```bash
IMAGE=ghcr.io/gavindpinto/homelab-provisioner:latest

docker run --rm -v "$PWD:/homelab:ro" $IMAGE ci/lint.sh

OP_SERVICE_ACCOUNT_TOKEN="$(op read 'op://HomelabMe/homelab-sa-ci-plan/credential')" \
  docker run --rm --network host -v "$PWD:/homelab:ro" -e OP_SERVICE_ACCOUNT_TOKEN $IMAGE ci/plan.sh

OP_SERVICE_ACCOUNT_TOKEN="$(op read 'op://HomelabMe/homelab-sa-ci/credential')" \
  docker run --rm --network host -v "$PWD:/homelab:ro" -e OP_SERVICE_ACCOUNT_TOKEN $IMAGE ci/dry-run.sh
```

`:ro` means the container can read the repo but not change it.

## Check

On [the PR that added this](https://github.com/GavinDPinto/homelab/pull/22):

- `lint` passed, `plan` said "No changes", and `dry-run` got `failed=0` on both VMs.
- Nothing private showed up in the public logs.
- **State lock:** locked the workspace in HCP Terraform (*Settings → Locking*) and ran `plan` again. It waited 2 minutes, then failed with `workspace already locked`. It passed after unlocking.

After merging, ran the playbook twice from my laptop. The second run said `changed=0`.

## Problems hit and how I fixed them

| Problem | Fix |
|---|---|
| CI's plan would have shown the VMs' LAN IPs in a public log. Terraform managed `inventory.ini`, which CI doesn't have, so every plan would offer to create it and print what's in it. | Made the inventory a `sensitive` output instead of a file, and `vm_ips` too. Terraform hides those in plans. |
| The dry run failed on GitHub with `Could not resolve hostname mon01`, even though the job was on the tailnet and the same test worked on my laptop. The container couldn't look up Tailscale names, probably because it didn't pick up Tailscale's DNS settings (a guess). | `--add-host` gives the container each VM's address, which the job gets from `tailscale ip -4 <vm>`. |
