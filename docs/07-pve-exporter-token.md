# 07 — pve-exporter API token (read-only)

- **Date:** 2026-12-11
- **Status:** done

## Why

pve-exporter (in the [observability lab](../observability-lab/), Phase 4) reads the Proxmox host's own metrics (CPU, memory, storage, VM status) through the Proxmox API, so it needs its own login.

- **Separate `prometheus@pve` user with only the built-in `PVEAuditor` role**, so if the token was stolen, they could only audit my Proxmox VE. They can't change or edit anything on my machine.
- **If that happens**, I just revoke the token in the Proxmox console and generate a new one.

## Commands (shell)

Ran on the host as root (`ssh hl-root`):

```bash
pveum user add prometheus@pve --comment "Read-only metrics for pve-exporter"
pveum acl modify / --users prometheus@pve --roles PVEAuditor
pveum user token add prometheus@pve exporter --privsep 0
```

| Command | What it does |
|---|---|
| `user add` | Creates the user with **no password**, so nobody can log in to the web UI as it; it's only used through its token. `@pve` users only exist inside Proxmox (not Linux accounts, can't SSH in). |
| `acl modify / ... PVEAuditor` | Gives it Proxmox's built-in **read-only** role on `/` (the whole server). |
| `token add ... --privsep 0` | Creates the token `prometheus@pve!exporter`. Privilege Separation off, so the token gets exactly the user's (read-only) rights. No `--expire`, so it never expires. |

The last command prints the token **secret** only once. Saved it in 1Password as **homelab-proxmox-exporter-token** (API Credential, `credential` field).

The secret **never goes in this repo**. Ansible keeps it encrypted in the vault (`vault_pve_exporter_token`) and writes it to a root-only env file on mon01.

To revoke: *Datacenter → Permissions → API Tokens → select `prometheus@pve!exporter` → Remove*, then make a new one with the last command, update the vault (`ansible-vault edit group_vars/all/vault.yml`) and re-run the playbook.

## Check

```bash
pveum user token permissions prometheus@pve exporter
```

Should only list `.Audit` privileges (nothing that creates, changes or deletes). Got:

```
┌────────────────┬─────────────────────────┐
│ ACL path       │ Permissions             │
╞════════════════╪═════════════════════════╡
│ /              │ Datastore.Audit (*)     │
│                │ Mapping.Audit (*)       │
│                │ Pool.Audit (*)          │
│                │ SDN.Audit (*)           │
│                │ Sys.Audit (*)           │
│                │ VM.Audit (*)            │
│                │ VM.GuestAgent.Audit (*) │
├────────────────┼─────────────────────────┤
│ /access        │ Datastore.Audit (*)     │
│                │ Mapping.Audit (*)       │
│                │ Pool.Audit (*)          │
│                │ SDN.Audit (*)           │
│                │ Sys.Audit (*)           │
│                │ VM.Audit (*)            │
│                │ VM.GuestAgent.Audit (*) │
├────────────────┼─────────────────────────┤
│ /access/groups │ Datastore.Audit (*)     │
│                │ Mapping.Audit (*)       │
│                │ Pool.Audit (*)          │
│                │ SDN.Audit (*)           │
│                │ Sys.Audit (*)           │
│                │ VM.Audit (*)            │
│                │ VM.GuestAgent.Audit (*) │
├────────────────┼─────────────────────────┤
│ /nodes         │ Datastore.Audit (*)     │
│                │ Mapping.Audit (*)       │
│                │ Pool.Audit (*)          │
│                │ SDN.Audit (*)           │
│                │ Sys.Audit (*)           │
│                │ VM.Audit (*)            │
│                │ VM.GuestAgent.Audit (*) │
├────────────────┼─────────────────────────┤
│ /pool          │ Datastore.Audit (*)     │
│                │ Mapping.Audit (*)       │
│                │ Pool.Audit (*)          │
│                │ SDN.Audit (*)           │
│                │ Sys.Audit (*)           │
│                │ VM.Audit (*)            │
│                │ VM.GuestAgent.Audit (*) │
├────────────────┼─────────────────────────┤
│ /sdn           │ Datastore.Audit (*)     │
│                │ Mapping.Audit (*)       │
│                │ Pool.Audit (*)          │
│                │ SDN.Audit (*)           │
│                │ Sys.Audit (*)           │
│                │ VM.Audit (*)            │
│                │ VM.GuestAgent.Audit (*) │
├────────────────┼─────────────────────────┤
│ /storage       │ Datastore.Audit (*)     │
│                │ Mapping.Audit (*)       │
│                │ Pool.Audit (*)          │
│                │ SDN.Audit (*)           │
│                │ Sys.Audit (*)           │
│                │ VM.Audit (*)            │
│                │ VM.GuestAgent.Audit (*) │
├────────────────┼─────────────────────────┤
│ /vms           │ Datastore.Audit (*)     │
│                │ Mapping.Audit (*)       │
│                │ Pool.Audit (*)          │
│                │ SDN.Audit (*)           │
│                │ Sys.Audit (*)           │
│                │ VM.Audit (*)            │
│                │ VM.GuestAgent.Audit (*) │
└────────────────┴─────────────────────────┘
Permissions marked with '(*)' have the 'propagate' flag set.
```

## Problems hit and how I fixed them

None.
