# 05 — Terraform API token

- **Date:** 2026-12-03
- **Status:** done

## Why

Terraform needs its own login to Proxmox for the [observability lab](../observability-lab/) (Phase 1).

- **API token**, since I can revoke it if anything is compromised.
- **Separate `terraform` user**, to keep its actions separate from mine/root. Also better if fewer things have root access.
- **Privilege Separation off**, since it's simpler: the `terraform` user will just have this role and token and won't do anything else.
- **No expiry**, since regenerating it would mean me doing manual stuff, and I want as much automation and hands-off as possible. I can always revoke it when I want.

## 1. Role (shell)

A role is a named list of permissions. Ran on the host as root:

```bash
pveum role add Terraform -privs "Datastore.AllocateSpace, Datastore.Audit, Datastore.AllocateTemplate, Sys.Audit, SDN.Use, VM.Allocate, VM.Audit, VM.Clone, VM.PowerMgmt, VM.Config.CDROM, VM.Config.Cloudinit, VM.Config.CPU, VM.Config.Disk, VM.Config.HWType, VM.Config.Memory, VM.Config.Network, VM.Config.Options, VM.GuestAgent.Audit"
```

Only what Terraform needs for this project (least privilege):

| Privileges | Why |
|---|---|
| `Datastore.AllocateSpace`, `Datastore.Audit` | create VM disks, see storage |
| `Datastore.AllocateTemplate` | download the Debian cloud image (images/ISOs count as "templates") |
| `SDN.Use` | connect VMs to `vmbr0` (`SDN.Audit` would only let it look) |
| `Sys.Audit` | read basic node info |
| `VM.Allocate`, `VM.Clone`, `VM.Audit`, `VM.PowerMgmt` | create, clone, see, start/stop VMs |
| `VM.Config.*` | set each VM's hardware and cloud-init |
| `VM.GuestAgent.Audit` | read each VM's IP from the guest agent, read-only (`Unrestricted` could run commands as root inside VMs) |

If Terraform later fails with `Permission check failed (..., <Privilege>)`, add just that one with `pveum role modify Terraform -privs "<Privilege>" -append`.

## 2. User (web UI)

*Datacenter → Permissions → Users → Add*

| Field | Value |
|---|---|
| User name | `terraform` |
| Realm | Proxmox VE authentication server (the `@pve` part, so the full name is `terraform@pve`) |
| Password | set; saved in 1Password (nothing should use it, Terraform uses the token) |

`@pve` users only exist inside Proxmox. They're not Linux accounts on the host, so this user can't SSH in.

## 3. Give the user the role (web UI)

*Datacenter → Permissions → Add → User Permission*

| Field | Value |
|---|---|
| Path | `/` (the whole server) |
| User | `terraform@pve` |
| Role | `Terraform` |
| Propagate | ✓ (also applies to everything under `/`, like VMs and storage) |

## 4. API token (web UI)

*Datacenter → Permissions → API Tokens → Add*

| Field | Value |
|---|---|
| User | `terraform@pve` |
| Token ID | `tf` (full ID: `terraform@pve!tf`) |
| Privilege Separation | **off**, so the token gets the user's permissions and needs no permission entry of its own |
| Expire | blank (never expires) |

Proxmox shows the token **secret** only once, in the popup after clicking Add. Saved it in 1Password as **homelab-proxmox-terraform-token**.

To revoke: *Datacenter → Permissions → API Tokens → select `terraform@pve!tf` → Remove*, then make a new one the same way.

The secret **never goes in this repo**. Terraform reads it from a gitignored `.env` / `terraform.tfvars` or an environment variable.

## Same thing from the shell (not run, for rebuilding)

Steps 2–4 should match these commands (the role step is the same as step 1):

```bash
pveum user add terraform@pve
pveum aclmod / -user terraform@pve -role Terraform      # propagates by default
pveum user token add terraform@pve tf --privsep 0       # prints the secret once
```

## Check

```bash
pveum role list --output-format yaml | grep -B1 'roleid: Terraform'   # privs line comes before roleid
pveum acl list
pveum user token list terraform@pve
```

From WSL, to prove the token actually logs in:

```bash
read -rs TOKEN_SECRET    # paste the secret from 1Password; not shown, not saved in history
curl -k -H 'Authorization: PVEAPIToken=terraform@pve!tf='"$TOKEN_SECRET" https://m710q:8006/api2/json/version
unset TOKEN_SECRET       # remove it from the shell when done
```

`-k` skips the certificate check (Proxmox uses a self-signed certificate). Got:

```json
{"data":{"release":"9.3","version":"9.3.1","repoid":"4cbab754a7da645d"}}
```

## Problems hit and how I fixed them

| Problem | Fix |
|---|---|
| First created the role with the example list from the bpg provider docs, which the docs call "likely too permissive". It included `Permissions.Modify` (the token could give itself admin), user/realm management, and `Sys.PowerMgmt` (reboot the host). | Trimmed it to the 18 privileges above with `pveum role modify Terraform -privs "..."` (without `-append` it replaces the whole list). Checked with the role list command under Check; the token still works. |
| Testing the token with `curl -k -H "Authorization: PVEAPIToken=terraform@pve!tf=$TOKEN_SECRET" ...` failed with `-bash: !tf=: event not found`. In bash, `!` means "re-run something from history" (history expansion), even inside double quotes. | Put the part with `!` in single quotes and keep only the variable in double quotes: `curl -k -H 'Authorization: PVEAPIToken=terraform@pve!tf='"$TOKEN_SECRET" https://m710q:8006/api2/json/version`. Works, returns the Proxmox version as JSON. |
