# homelab

My first homelab: notes on how it's built, plus the code that runs it.

> **Goal:** if the SSD dies, I can rebuild everything from this repo.

## Hardware

| Part | Details |
|---|---|
| Machine | Lenovo ThinkCentre M710q Tiny (refurbished) |
| CPU | Intel Core i5-7400T (4C/4T, 35W, HD Graphics 630) |
| RAM | 16GB DDR4 (max 32GB) |
| Storage | 256GB NVMe SSD (WD PC SN730) |
| Network | 1GbE onboard Intel NIC |
| Hypervisor | Proxmox VE 9.3 |
| Remote access | Tailscale (`https://m710q:8006`) |

Full details: [docs/01-hardware.md](docs/01-hardware.md)

## Status

- [x] Server bought and arrived
- [x] Ethernet cable, USB stick, USB keyboard and mouse
- [X] DisplayPort → HDMI dongle (have a HDMI to HDMI cable already)
- [x] Install Proxmox VE
- [x] Switch host networking to DHCP (portable between housing and home)
- [x] Set up remote access (Tailscale)
- [x] [Observability lab](observability-lab/): Terraform VMs + Ansible + monitoring + email alerts, rebuilt from scratch to prove it
- [ ] Test on the other network after the first move
- [ ] First container

## Observability lab

My first infrastructure-as-code project. The code is in [terraform/](terraform/) and [ansible/](ansible/):

- **Terraform** creates 2 Debian 13 VMs on Proxmox: `mon01` and `svc01`.
- **Ansible** configures them: my user, key-only SSH, automatic updates, Tailscale, node_exporter and Grafana Alloy on every VM.
- **mon01** runs Prometheus, Grafana, Loki, Alertmanager and pve-exporter in Docker Compose. Grafana is only reachable on my tailnet (`tailscale serve`).
- **Email alerts** via Gmail: HostDown, DiskAlmostFull, HighMemory, HighCPU, ProxmoxNodeDown. A Watchdog alert pings healthchecks.io, so I also get an email if mon01 itself dies.

Rebuild everything (after the one-time manual setup in docs 05–09):

```bash
cd terraform && source .env && terraform apply
terraform output -raw ansible_inventory > ../ansible/inventory.ini
cd ../ansible && ansible-playbook site.yml
```

Step-by-step log, decisions and problems hit: [observability-lab/PROGRESS.md](observability-lab/PROGRESS.md)

## Docs

| Doc | What it covers |
|---|---|
| [Hardware](docs/01-hardware.md) | What I bought, specs, other gear, upgrade ideas |
| [Proxmox install](docs/02-proxmox-install.md) | Flashing the USB, BIOS, installer choices, updates |
| [Networking](docs/03-networking.md) | Switching the host to DHCP so it works on any network |
| [Tailscale](docs/04-tailscale.md) | Remote access from anywhere |
| [Terraform API token](docs/05-terraform-api-token.md) | Proxmox role, user and API token for Terraform |
| [Cloud-init template](docs/06-cloud-init-template.md) | Debian 13 template (VM 9000) that Terraform clones, plus the guest-agent cloud-init snippet |
| [pve-exporter token](docs/07-pve-exporter-token.md) | Read-only Proxmox user and API token for the pve-exporter metrics |
| [HCP Terraform](docs/08-hcp-terraform.md) | Where the Terraform state is stored, and the token to reach it |
| [1Password and SSH key](docs/09-1password-and-ssh-key.md) | Which vault holds which secrets, and the homelab-only SSH key |
| [Provisioner container](docs/10-provisioner.md) | One image with Terraform, Ansible and the other tools, for CI and my laptop |
| [CI access](docs/11-ci-access.md) | What GitHub Actions can reach in the homelab, before and after I approve a run |
| [PR checks](docs/12-pr-checks.md) | What runs on every pull request, approving the Ansible dry run, and how `main` is protected |
| [Decisions](docs/decisions/) | Short notes on *why* I chose things ([template](docs/decisions/0000-template.md)) |

## Repo layout

```
homelab/
├── README.md
├── docs/
│   ├── 01-hardware.md
│   ├── 02-proxmox-install.md
│   ├── 03-networking.md
│   ├── 04-tailscale.md
│   ├── 05-terraform-api-token.md
│   ├── 06-cloud-init-template.md
│   ├── 07-pve-exporter-token.md
│   ├── 08-hcp-terraform.md
│   ├── 09-1password-and-ssh-key.md
│   ├── 10-provisioner.md
│   ├── 11-ci-access.md
│   ├── 12-pr-checks.md
│   └── decisions/
│       ├── 0000-template.md
│       ├── 0001-used-mini-pc.md
│       ├── 0002-proxmox.md
│       ├── 0003-tailscale.md
│       └── 0004-hcp-terraform-state.md
├── terraform/           VMs + the Ansible inventory for my laptop
├── ansible/             site.yml + roles (base, tailscale, node_exporter, docker, monitoring, alloy)
├── ssh-keys/            public SSH keys allowed on the VMs (mine and CI's)
├── provisioner/         container image with all the tools
├── ci/                  scripts for the PR checks
├── .github/workflows/   PR checks, and publishing the provisioner image
├── observability-lab/
│   └── PROGRESS.md      progress log, decisions, problems hit
└── .gitignore
```

## Rules for this repo

- **No secrets.** Passwords, auth keys, API tokens and private keys stay out of git. The lab's Ansible vault file is committed, but only encrypted (its password lives in 1Password).
- **No identifying network info** (MAC addresses, public IPs), since the repo is public.
