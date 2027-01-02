# 08 — HCP Terraform (remote state)

- **Date:** 2027-01-01
- **Status:** done; GitHub Actions has its own tokens, see [11 — CI access](11-ci-access.md)

## Why

GitHub Actions needs the Terraform state too, so it can't only live on my laptop. Full reasons: [decision 0004](decisions/0004-hcp-terraform-state.md).

## 1. Organization and workspace (web UI)

At [app.terraform.io](https://app.terraform.io), made an account, the organization `gavin-org`, and a **CLI-driven** workspace:

| Field | Value |
|---|---|
| Workspace name | `homelab` |
| Project | Default Project |
| Description, tags | blank |

Then in the workspace, *Settings → General*:

| Field | Value |
|---|---|
| Execution mode | **Local (custom)**. The default is remote, which runs Terraform on HCP's servers, and those can't reach my Proxmox. |
| Remote state sharing | *Share with specific workspaces*, none selected, so no other workspace can read this state |

Set the execution mode **before** running `terraform init`.

## 2. API token (web UI)

*Account settings → Tokens*

| Field | Value |
|---|---|
| Expiry | 12 months, to avoid the hassle of renewing it often. Expires **2028-01-01**, with a reminder set before that. |

Saved it in 1Password (vault HomelabMe) as **homelab-hcp-terraform-token**, in the `credential` field.

The token **never goes in this repo**. The gitignored `terraform/.env` reads it from 1Password:

```bash
export TF_TOKEN_app_terraform_io="$(op read 'op://HomelabMe/homelab-hcp-terraform-token/credential')"
```

Terraform picks up that variable by itself. Didn't use `terraform login`, because it saves the token on disk in plain text.

To renew: make a new token the same way and replace the value in the same 1Password item. Only Terraform stops working if it expires; the VMs keep running.

## 3. Move the state

Saved a copy of the state file in 1Password first. Then added this inside the `terraform { }` block in [terraform/versions.tf](../terraform/versions.tf):

```hcl
cloud {
  organization = "gavin-org"
  workspaces {
    name = "homelab"
  }
}
```

```bash
cd terraform
source .env
terraform init    # answered "yes" to copying the existing state to HCP
```

Afterwards, deleted the leftover local `terraform.tfstate` and `terraform.tfstate.backup`.

## Check

`terraform plan` should find the existing VMs. Got:

```
No changes. Your infrastructure matches the configuration.
```

To test the lock, left this waiting at its prompt in one terminal (it would only recreate the Ansible inventory file, which Terraform [no longer manages](12-pr-checks.md#inventory-for-my-laptop)):

```bash
terraform apply -replace='local_file.ansible_inventory'
```

`terraform plan` in a second terminal was blocked by the state lock. Answered `no` to the first one.

- [x] Test the lock from GitHub Actions: [12 — PR checks](12-pr-checks.md#check)

## Problems hit and how I fixed them

None, setup was pretty straightforward.
