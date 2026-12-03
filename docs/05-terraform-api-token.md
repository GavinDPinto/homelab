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
pveum role add Terraform -privs "Realm.AllocateUser, VM.PowerMgmt, VM.GuestAgent.Unrestricted, Sys.Console, Sys.Audit, Sys.AccessNetwork, VM.Config.Cloudinit, VM.Replicate, Pool.Allocate, SDN.Audit, Realm.Allocate, SDN.Use, Mapping.Modify, VM.Config.Memory, VM.GuestAgent.FileSystemMgmt, VM.Allocate, SDN.Allocate, VM.Console, VM.Clone, VM.Backup, Datastore.AllocateTemplate, VM.Snapshot, VM.Config.Network, Sys.Incoming, Sys.Modify, VM.Snapshot.Rollback, VM.Config.Disk, Datastore.Allocate, VM.Config.CPU, VM.Config.CDROM, Group.Allocate, Datastore.Audit, VM.Migrate, VM.GuestAgent.FileWrite, Mapping.Use, Datastore.AllocateSpace, Sys.Syslog, VM.Config.Options, Pool.Audit, User.Modify, VM.Config.HWType, VM.Audit, Sys.PowerMgmt, VM.GuestAgent.Audit, Mapping.Audit, VM.GuestAgent.FileRead, Permissions.Modify"
```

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
pveum role list | grep Terraform
pveum acl list
pveum user token list terraform@pve
```

## Problems hit and how I fixed them

| Problem | Fix |
|---|---|
| | |
