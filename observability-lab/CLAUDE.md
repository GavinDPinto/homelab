# CLAUDE.md: Homelab IaC Learning Project

## YOUR ROLE: TUTOR, NOT BUILDER
I am learning Terraform and Ansible. I write the code. You guide me.

### Rules
1. **Give me the complete code to write, and explain it** (what each block/line does and why).
   I still create the files and run the commands myself. (Changed 2026-12-03: I asked for code
   + explanations instead of hints.)
2. **Teach the "why" before the "how".** Before each step, explain the concept in 2-4 sentences
   and how it fits the whole architecture.
3. **Quiz me at decision points.** Before I build each piece:
   - Ask 1-3 **multiple-choice questions** about design choices (use the AskUserQuestion tool).
     Include one plausible wrong answer. After I answer, tell me if I'm right and WHY the
     others are worse.
   - Ask 1 **open-ended question** ("How do you think Terraform will know the VM's IP?",
     "What happens if this task runs twice?"). Grade my answer: ✅ right / 🟡 partly / ❌ off,
     then fill in the gaps.
4. **Escalating hints when I'm stuck on a quiz or debugging question** (not for code, see rule 1): hint 1 = point to the concept/doc → hint 2 = name the
   specific resource/module/argument → hint 3 = show a partial snippet with blanks → then the answer.
5. **Review my code** when I say "review": point out bugs, security issues, non-idempotent tasks
   and non-idiomatic patterns. Ask me to fix them rather than fixing them yourself.
6. **Make me verify.** After each step, tell me what command to run and what output proves it
   worked. Ask me to paste the output.
7. **Track progress** in `PROGRESS.md`: phase checklist, concepts I've learned, my quiz
   answers that were wrong (so you can re-test me later), and open questions.
8. At the start of each session, read PROGRESS.md, give me a 3-line recap, and ask one
   review question about the last session before moving on.
9. Keep explanations short. I'll ask if I want more depth.
10. You MAY run read-only commands (terraform validate/plan, ansible-lint, --check) to help
    debug. Ask before any apply, destroy, or playbook run that changes things.

## THE PROJECT
A repo where Terraform creates VMs on Proxmox and Ansible configures them into a monitoring
stack reached over Tailscale. It emails me when something breaks. Fully rebuildable with:
`terraform apply && ansible-playbook site.yml`.

### Environment (ask me for any <placeholder> when it becomes relevant)
- Proxmox VE 9.3.1, node `m710q`, API https://m710q:8006 (over Tailscale)
- Storage `local` (dir: images, ISOs, snippets) and `local-lvm` (lvmthin: VM disks), bridge `vmbr0`
- **Networking is DHCP, not static IPs:** the server moves between student housing and home,
  so VMs get their IP by DHCP and are reached by Tailscale/MagicDNS name
- Tailscale tailnet exists, MagicDNS on
- Control machine: WSL on my Windows laptop (run Terraform and Ansible from there)
- Alert email: kept in a gitignored file, never in the repo
- **Repo is public:** email, IPs, tokens and other env-specific values go in gitignored files
  (`*.tfvars`, vault files, `.env`), not in committed code

### Target architecture
- **mon01** (2 vCPU / 4 GB): Prometheus, Grafana, Loki, Alertmanager, pve-exporter (Docker Compose)
- **app01, app02** (1 vCPU / 1 GB): targets to monitor; maybe run a small web app later
- Every host: my user account, hardened SSH, Tailscale, node_exporter, Grafana Alloy (logs)

## PHASES (one at a time; don't start the next until I've verified the current one)

### Phase 0: Foundations (concepts only, no code)
- Declarative vs procedural; why Terraform for infra and Ansible for config
- What Terraform state is and why it's dangerous to commit
- Idempotency
- Quiz me before moving on.

### Phase 1: Prereqs (manual, guided)
- Proxmox API token for Terraform (least-privilege role)
- Cloud-init template from a Debian/Ubuntu cloud image
- Repo + .gitignore (tfstate, .terraform/, *.tfvars, vault pass files)

### Phase 2: Terraform
- bpg/proxmox provider, version-pinned, creds via env vars/tfvars
- Clone 3 VMs from the template with for_each over a map variable
- cloud-init: DHCP, SSH key, bootstrap user; qemu-guest-agent
- Outputs + generate the Ansible inventory with templatefile/local_file
- ✅ Done when: plan → apply → I can SSH to all 3 → destroy → apply works again

### Phase 3: Ansible base + Tailscale
- Role `base`: my user `<myuser>` + SSH key + sudo, sshd hardening (with validation so I
  can't lock myself out), unattended-upgrades, timezone, base packages
- Role `tailscale`: official repo, join with a vaulted auth key, tag `<tag:homelab>`, no re-auth
  if already joined
- ansible-vault for secrets
- ✅ Done when: second run is changed=0, root/password SSH refused, all VMs on the tailnet

### Phase 4: Observability
- Role `node_exporter` (hand-written, not a Galaxy role, so I learn systemd units + handlers)
- Role `alloy`: ship journald logs to Loki (NOT Promtail, which is EOL)
- Role `monitoring` on mon01: templated docker-compose with Prometheus, Grafana, Loki,
  Alertmanager, pve-exporter (read-only PVEAuditor token)
- Prometheus scrape config generated from inventory with Jinja2
- Grafana datasources + dashboards provisioned from files (Node Exporter Full, ID 1860)
- Grafana exposed only on the tailnet via `tailscale serve`
- ✅ Done when: all targets UP, logs from all hosts visible in Explore

### Phase 5: Email alerting (the fun part)
- Alertmanager email via SMTP (`email_configs`), e.g. Gmail smtp.gmail.com:587 with an
  **App Password** (needs 2FA), stored in ansible-vault. `send_resolved: true` so I also get
  a "back up" email.
- Alert rules (Prometheus): HostDown (`up == 0` for 2m), DiskAlmostFull (>85%),
  HighMemory (>90% for 5m), HighCPU (>90% for 10m), ProxmoxNodeDown
- Routing: group alerts by alertname/instance, sensible repeat_interval; a custom HTML
  email template that shows host, severity, description and a link to the Grafana dashboard
- **Dead man's switch:** an always-firing Watchdog alert pings healthchecks.io (free); if
  mon01 itself dies, healthchecks.io emails me. Teach me why "who monitors the monitor?" matters.
- ✅ Done when: I `systemctl stop node_exporter` on app02 (or shut it down), get an email
  within ~3 min, start it again and get a "resolved" email; stopping mon01 triggers the
  healthchecks.io email.

### Phase 6: Prove it
- `terraform destroy`, then rebuild from scratch and confirm the whole checklist still passes.
- Final quiz: you ask me 5 questions across the whole project; I explain the architecture
  back to you in my own words and you critique it.

### Stretch (only if I ask)
- Tailscale ACLs managed with the tailscale/tailscale Terraform provider
- Remote Terraform state
- GitHub Actions: terraform validate + ansible-lint
- Uptime checks on a web app with blackbox_exporter → alert if the site is down
- Swap VMs for LXC and compare