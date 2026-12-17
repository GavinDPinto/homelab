# Progress

## Phases
- [x] Phase 0: Foundations (concepts + quiz), done 2026-12-03
- [x] Phase 1: Prereqs (API token, cloud-init template, repo + .gitignore), done 2026-12-03
- [x] Phase 2: Terraform (3 VMs), done 2026-12-03
- [x] Phase 3: Ansible base + Tailscale, done 2026-12-10
- [x] Phase 4: Observability, done 2026-12-11
- [x] Phase 5: Email alerting, done 2026-12-16
- [x] Phase 6: Prove it (destroy + rebuild, final quiz), done 2026-12-16 (in another session)

## Decisions
- 2026-12-02: VMs use DHCP, not static IPs (server moves between housing and home)
- 2026-12-02: Control machine is WSL on the Windows laptop
- 2026-12-02: Email and env values go in gitignored files (repo is public)
- 2026-12-02: 3 VMs (~6 GB RAM total) fit on the 16 GB host
- 2026-12-03: Template OS is Debian 13 (same base as the Proxmox 9 host)
- 2026-12-03: Terraform (not OpenTofu), the name employers use; provider bpg/proxmox pinned with `~>`
- 2026-12-03: 1Password CLI (`op`) works in WSL. Gitignored `.env` holds only an `op read`
  reference, so `source .env` pulls the token into the shell; no secret on disk
- 2026-12-03: terraform.tfstate backed up as 1Password Document `homelab-terraform-state`
  (Personal vault) after any apply that changes things: `op document edit`; restore with
  `op document get ... --out-file terraform.tfstate`
- 2026-12-03: qemu-guest-agent gets installed by cloud-init on first boot (set by Terraform),
  not baked in by hand
- 2026-12-03: cloud-init user on every VM is `gavin` (same user Ansible manages in Phase 3)
- 2026-12-03: The agent's vendor-data snippet goes on the host once by hand (option A,
  documented like the template); Terraform only references it, so no SSH from Terraform to
  the host
- 2026-12-10: VMs join the tailnet with a reusable, pre-approved auth key tagged `tag:homelab`
  (90-day expiry, not ephemeral), stored encrypted in `group_vars/all/vault.yml`
- 2026-12-10: Vault password lives in 1Password (`homelab-ansible-vault`); committed
  `vault-pass.sh` runs `op read`, wired up with `vault_password_file` in ansible.cfg

## How we work
- From 2026-12-03 (step 2.3): Claude gives the full code with explanations instead of hints
  (lab CLAUDE.md rule 1 updated). Quizzes, verification and re-tests continue.

## Concepts learned
- Declarative (describe the end result) vs procedural (list the steps)
- Terraform builds infrastructure (VMs via Proxmox API); Ansible configures inside them (over SSH)
- `terraform plan` compares code vs real world and shows only the difference (drift → recreate)
- `terraform.tfstate` = Terraform's memory (name → real VM ID + settings); can hold secrets in
  plain text → never commit; lose it and Terraform forgets what it built
- Recovery if state is lost: `terraform import`, or delete VMs by hand and re-apply (VMs are disposable)
- `terraform import` links an existing real resource to the code by writing it into state; it
  doesn't create/change anything or write code
- Idempotent = 2nd run succeeds AND changes nothing; pattern is "check first, act only if needed"
- Ansible summary: `ok` = already correct, `changed` = had to act; 2nd run should be `changed=0`
- Proxmox API login = user (who, holds the role) + API token (the revocable key); token ID is
  `user@realm!tokenname`. Least privilege: dedicated `terraform@pve` user with a custom role
- Privilege Separation off = token gets the user's permissions (fine when the user exists only
  for that token); a read-only token for pve-exporter (Phase 4) gets its own user
- Bash: `!` inside double quotes triggers history expansion → put it in single quotes
- `.gitignore`: last matching rule wins (`!` lines must come after the rule they undo); a
  pattern without `*` matches only that exact name; git doesn't track empty folders (.gitkeep)
- `.gitignore` must be right before the first commit of a secret; ignoring later doesn't erase history
- Commit `.terraform.lock.hcl` (pins provider versions) and encrypted `vault.yml`; ignore
  `*.tfstate`, `.terraform/`, `*.tfvars`, `.vault_pass`. Back up the vault password in 1Password
- Terraform loads every .tf file in a folder as one config; data source = read-only lookup
- bpg provider is renaming `proxmox_virtual_environment_*` → `proxmox_*`; check docs for new names
- cloud-init user data (Proxmox-generated: user, keys, network) vs vendor data (merged on top)
- `ssh -J hl-root` jumps through the Proxmox host to reach VMs from anywhere
- Rebuilt VM = new SSH host key on a maybe-reused IP → "REMOTE HOST IDENTIFICATION HAS
  CHANGED" → `ssh-keygen -R <ip>`
- Referencing another resource's value = implicit dependency; Terraform orders the work
  itself and shows "(known after apply)" for values that don't exist yet
- WSL `ssh` is aliased to Windows `ssh.exe` (1Password agent, Windows known_hosts); programs
  like Ansible use Linux `/usr/bin/ssh` (WSL key file + WSL known_hosts). `command ssh` skips
  the alias. No terminal (Ansible) = SSH can't ask "trust this host?" → "Host key verification
  failed" / "Connection closed by UNKNOWN port 65535"
- Ansible keeps no state: each module checks the live VM every run (the VM is the state).
  So deleting a task doesn't undo it; use `state: absent`. Terraform: delete code → destroy.
- `shell`/`command` modules always report CHANGED (Ansible can't tell what a command did);
  in playbooks, read-only commands get `changed_when: false`
- `terraform validate` = syntax only, offline; `plan` needs the API (fails if Tailscale is off)
- Docs' example permission lists are "works for everything", not least privilege: trim to what
  the project needs, add more only when an error names a missing privilege
- Cloud image + cloud-init + template → Terraform clones it, cloud-init personalizes each copy
  on first boot; qemu-guest-agent reports the DHCP IP to Proxmox (how Terraform learns it)
- Clones are copies made once: changing the template later doesn't touch existing VMs → keep
  the template minimal, make ongoing changes with Ansible (or rebuild)
- ansible-vault: password → (PBKDF2 + random salt) → AES-256 key; the salt sits in the file,
  plain text only ever exists in memory. `vault_` prefix + plain vars.yml shows which secrets
  exist without decrypting. `group_vars/all/` loads for every host automatically
- `register:` saves a task's result; `when: x is changed` runs a task only after a change
  (refresh apt only on the run that added the repo); facts like `distribution_release` come
  from the VM, so nothing is hard-coded
- `no_log: true` hides a task's arguments/output (secrets) even on failure or with -v
- Bootstrap chicken-and-egg: Ansible must SSH in before it can install Tailscale, so the
  inventory uses the DHCP IP + `hl-root` jump (host is already on the tailnet); MagicDNS names
  only work after the tailscale role ran. Rebuild gotcha: old `mon01` device still in the
  tailnet → new one becomes `mon01-1`; remove old devices in the admin console first
- systemd unit: [Unit] ordering (After=network-online), [Service] User/ExecStart/Restart=on-failure
  + sandboxing (ProtectSystem=strict etc.), [Install] WantedBy = what `enabled` hooks into;
  `daemon_reload` after changing unit files. `template` = copy + Jinja2 variables
- get_url `checksum: sha256:<url of sums file>` verifies downloads; keep downloads out of /tmp
  (Debian 13 wipes it on boot → re-download → not idempotent); `unarchive creates:` skips
- Grafana provisioning: data sources (YAML) + dashboard provider (folder of JSON) loaded at
  startup; provisioned dashboards can't be saved from the UI → export JSON into the role.
  Compose services reach each other by service name (`http://prometheus:9090`).
  `GF_SECURITY_ADMIN_PASSWORD` only applies when grafana.db is first created
- Secrets on the VM: keep compose.yml secret-free, put secrets in a 0600 env file (`no_log`)
- Same DNS settings, different results: Docker gives containers `ndots:0`. Go programs
  (Prometheus) still try the search domain; musl/Alpine (pve-exporter) then never does, so
  bare `m710q` fails ("Try again"). Fix: `dns_opt: [ndots:1]`. Debug path: target lastError
  (HTTP 500) → `docker logs` → compare /etc/resolv.conf → test in a throwaway `docker run`
- A machine's own name doesn't go through Tailscale: /etc/hosts maps it to 127.0.1.1 and
  systemd-resolved adds the machine's own addresses (IPv6 first), none of which hit
  `tailscale serve` or Docker's 127.0.0.1 port. To reach a service on yourself, use 127.0.0.1
- PromQL basics: a metric name (`node_load1`) returns one series per target, filter with labels
  (`{group="apps"}`); load average = processes running or waiting, compare to core count
- Containers on mon01 don't get Tailscale DNS for free: host uses systemd-resolved (127.0.0.53
  stub, MagicDNS only on the tailscale0 link), Docker hands containers the eth0 upstreams
- Tags: devices joined with a tagged key belong to the tag, not your user, so they don't expire
  with your login and can get their own access rules

- Jinja2 (Ansible) and Go templates (Prometheus/Alertmanager) both use `{{ }}`: a file full
  of Go template code goes on with `copy` from `files/`; inside a `.j2` file, wrap Go parts
  in `{% raw %}...{% endraw %}` so Jinja leaves them alone
- Alertmanager email template: `define "email.subject"` / `"email.html"`, loaded with a
  `templates:` glob; the file must also be mounted into the container
- Dead man's switch ("who monitors the monitor?"): Watchdog = `vector(1)`, always firing,
  routed to a webhook that pings healthchecks.io every minute (`repeat_interval: 1m`). If
  mon01, Prometheus, Alertmanager or the internet dies, pings stop and healthchecks.io emails
  from outside. `up == 1` is wrong: it depends on target health, not just the pipeline
- A ping URL is a secret (anyone holding it can fake "healthy") → vault, never the repo
- `docker compose up <svc>` without `-d` attaches to the logs; Ctrl+C stops it

## Quiz answers to re-test
- 2026-12-03: template `qm` commands were "show me the answer" → later ask what each line
  does (import-from, ide2 cloudinit, boot order, serial console, agent, qm template)
- 2026-12-03: step 2.1 files (versions.tf, providers.tf, main.tf) were "show me the answer"
  → later ask: what `~> 1.17` vs `~> 0.125.0` allow, what a data source is, how
  `data.<type>.<name>.<attr>` references work
- 2026-12-03: step 2.2 app01 resource was "show me the answer" → later ask: what the clone
  block does, why agent is off for now, what stop_on_destroy is for
- 2026-12-03: step 2.2b variables.tf + for_each vms.tf were "show me the answer" → later ask:
  each.key vs each.value, map(object) type, why the disk block must say scsi0
- 2026-12-03 Q19 (first shuffled quiz): picked "put the package in user_account" ❌. user_account
  only has username/keys/password; extra packages go in a vendor-data snippet (merged on top;
  custom user-data would REPLACE Proxmox's generated user + key).
- 2026-12-03 Q20: picked "C: dedicated terraform user" as the bad idea ❌. The bad one is SSH
  as root: gives Terraform full root on the host and undoes the least-privilege token. C is the
  least-privilege way to upload (more setup ≠ bad).
- 2026-12-03: `pvesm set local --content` + snippet file were "show me the answer" → later
  ask: why the full content list is needed, what #cloud-config / packages / runcmd do
- 2026-12-03 open question (how a DHCP IP reaches Terraform) 🟡: thought the agent sends the
  IP over the network to Terraform. Actually: cloud-init installs/starts agent → Proxmox asks
  agent over a private virtual channel → Terraform asks Proxmox API (VM.GuestAgent.Audit).
  Terraform pulls; agent never pushes.
- 2026-12-03 Q5: picked `useradd gavin` as idempotent. It isn't: the 2nd run errors with
  "user already exists" even though the end result is the same. Idempotent = 2nd run succeeds
  AND changes nothing. → Re-tested 2026-12-03 (Q25, shuffled): ✅
- 2026-12-10 Q30: picked "always run `tailscale up --authkey`" ❌. Joining is not idempotent:
  a command task reports changed every run, and re-auth fails once the 90-day key expires.
  Right: read `tailscale status` first (changed_when: false), run `up` only if not Running.
- 2026-12-10 Q37: picked "`curl get.docker.com | sh`" ❌. A shell task always reports changed,
  can't be pinned, and runs a script you never read as root. Right: Docker's signed apt repo
  (same pattern as Tailscale) → apt module is idempotent. docker.io = older, no compose plugin.

- 2026-12-16 (step 5.3b): picked `template` module for the Go email template ❌. Jinja
  would try to fill `{{ .Labels.instance }}` and fail. Right: `copy` from `files/`.
- 2026-12-16 (step 5.4): picked `up > 0 or up == 0` for Watchdog ❌. Right: `vector(1)`
  (no dependency on targets, one alert). Picked ping URL straight in alertmanager.yml.j2 ❌.
  Right: vault (it's a secret, repo is public). Open question (why not `up == 1`) was "idk".

## Open questions
- Tailscale auth key expires ~2027-03-10: VMs already joined keep working, but a rebuild after
  that needs a new key → `ansible-vault edit group_vars/all/vault.yml`
- Later (after Phase 6 manual cleanup): automate removing old tailnet devices before a rebuild
  with a `teardown.yml` that calls the Tailscale API (OAuth client in vault). Ephemeral keys
  rejected: moving the server = offline = VMs removed from the tailnet
- Later: 1Password SSH agent for Ansible's SSH keys (currently a shared ed25519 key file)

## Session log
- 2026-12-02: Read the project plan, settled the 4 conflicts above. Phase 0 not started.
- 2026-12-03: Phase 0 part 1 (declarative vs procedural): 2/2 multiple choice right, open
  question ✅ (missed only the state file's role, covered in part 2).
- 2026-12-03: Phase 0 part 2 (state): 2/2 multiple choice right, open question 🟡 (got the
  problem; recovery options were new).
- 2026-12-03: Phase 0 part 3 (idempotency): 1/2 multiple choice (missed Q5 useradd), open
  question ✅. Phase 0 done. Next: Phase 1.
- 2026-12-03: Phase 1 step 1 done: role + `terraform@pve` user (role on `/`) + token
  `terraform@pve!tf` (privilege separation off, no expiry), secret in 1Password. Verified with
  curl to /api2/json/version → Proxmox VE 9.3.1. Q7 + Q8 right, open question ✅.
- 2026-12-03: Review found the role (copied from bpg docs' example) way too permissive
  (Permissions.Modify = self-promote to admin). Trimmed to 18 privileges via hint 3 (filled
  all 3 blanks right); verified with pveum role list + curl. Docs: docs/05.
- 2026-12-03: Phase 1 step 2 done: Debian 13 genericcloud image (checksum OK) → template VM
  9000 `debian13-template` on local-lvm (3G disk, agent on, cloud-init drive, serial console).
  Verified with `qm config 9000` (template: 1). Docs 06 still to write.
- 2026-12-03: docs/06 written + committed. Phase 1 step 3 quiz: Q12 (commit lock file) + Q13
  (ignore only .vault_pass) right, open question (vault password backup) ✅.
- 2026-12-03: Phase 1 step 3 done: `terraform/` + `ansible/` folders (.gitkeep); root
  .gitignore now also blocks `*.tfvars`, `*.tfvars.*` (except `*.tfvars.example`), `crash.log`,
  `.vault_pass`. Review caught 2 no-op lines + missing tfvars.json, fixed. Verified with
  `git check-ignore -v`. Phase 1 done. Next: Phase 2 (Terraform).
- 2026-12-03: Phase 2 step 2.1 done: Terraform 1.17.3 + 1Password CLI in WSL, `.env` with
  `op read` reference. versions.tf (bpg ~> 0.125.0), providers.tf (insecure only), main.tf
  reads `data.proxmox_version` → `terraform plan` shows pve_version = "9.3.1". Fixed a
  deprecation warning (old long name → `proxmox_version`). Open question (Tailscale off) ✅.
- 2026-12-03: Step 2.2 first VM: `proxmox_virtual_environment_vm.app01` (stable resource; the
  short `proxmox_vm` is experimental) full clone of 9000 → VM 100, running, console shows
  cloud-init set hostname app01 + fresh SSH host keys, `app01 login:`. First real
  terraform.tfstate (gitignored ✅). Q15 (full clone) + Q16 (drift) right, open question
  (destroy leaves template alone, via state) ✅.
- 2026-12-03: Step 2.2b: `vms` map variable + for_each → mon01 (2c/4096/20G), app01 + app02
  (1c/1024/10G); plan was 3 add / 1 destroy (address changed .app01 → .vm["app01"]) as
  predicted. State: one scsi0 disk each (resized, not added). VM IDs auto-assigned 101-103.
  Q17 (address change) + Q18 (for_each over count) right.
- 2026-12-03: Step 2.3 done: snippets enabled on `local`, vendor-data snippet
  `local:snippets/qemu-guest-agent.yaml` (by hand, option A); `initialization` block (DHCP,
  user gavin + ed25519 key, vendor_data_file_id), agent on. destroy → apply (3 added), DHCP IPs
  in state via the agent. SSH via `ssh -J hl-root gavin@<ip>` into all 3: agent active, disk
  grown (9.7G / 20G), passwordless sudo ok. Snippet documented in docs/06 step 3.
- 2026-12-03: Step 2.4 quiz (shuffled): Q21 gitignore the generated inventory, Q22 terraform
  apply refreshes IPs after a move, Q23 pick the IP by interface name (eth0) all right.
- 2026-12-03: Step 2.4 done: hashicorp/local ~> 2.9, `group` field in the vms map,
  `local.vm_ips` (IP on eth0) + `vm_ips` output, inventory.tftpl → local_file writes
  ansible/inventory.ini ([apps], [monitoring], ansible_user=gavin, ProxyJump hl-root),
  gitignored. Plan was 1 to add. Asked how outputs work before VMs exist → (known after
  apply) + implicit dependencies.
- 2026-12-03: Phase 2 final check passed: cleared old host keys → destroy (4) → apply from
  nothing (4 added; DHCP gave all-new IPs, inventory followed) → SSH loop over the generated
  inventory printed app01, app02, mon01. Phase 2 done. Next: Phase 3 (Ansible base + Tailscale).
- 2026-12-03: Phase 3 start: state backed up to 1Password (`op document create` worked).
  Ansible core 2.21.7 via `pipx install --include-deps ansible` (Ubuntu's apt has old 2.16).
  Quiz: Q24 (agentless = SSH + Python), Q25 re-test of Q5 shuffled (user module ✅, now
  fixed), Q26 (ping = SSH login + Python, not ICMP) all right.
- 2026-12-03: Step 3.1 done: ansible/ansible.cfg (inventory.ini, interpreter auto_silent,
  pipelining), inventory template adds StrictHostKeyChecking=accept-new (local_file -/+,
  VMs untouched). Ping failed "Connection closed by UNKNOWN port 65535": Linux ssh had never
  trusted m710q (interactive `ssh` is aliased to Windows ssh.exe). Fixed with
  `command ssh hl-root exit` (no passphrase prompt). `ansible all -m ping` → 3× pong
  (Python 3.13 on Debian 13).
- 2026-12-03: Step 3.2 quiz (shuffled): Q27 (00- prefix, first value wins in sshd drop-ins),
  Q28 (validate = bad config never goes live), Q29 (notify a handler) all right. Open
  question (locked out of app01, no password) ✅ rebuild it; refined: `-replace` just app01.
- 2026-12-03: base role (site.yml + roles/base defaults/tasks/handlers): canary on app01 with
  --check --diff then real, then all (app02/mon01 changed=5 + handler), 2nd run changed=0 on
  all 3 ✅. `sshd -T` on all 3: permitrootlogin/passwordauthentication/
  kbdinteractiveauthentication no (00- file wins). Root and password SSH → "Permission denied
  (publickey)" ✅. Step 3.2 done.
- 2026-12-10: Step 3.3 quiz: Q30 ❌ (see re-test list), Q31 (no_log hides the auth key) ✅,
  Q32 re-test of Q13 shuffled (vault password in 1Password + script) ✅.
- 2026-12-10: tailscale role + vault (tag:homelab in tagOwners, tagged reusable key in
  vault.yml, vault-pass.sh → 1Password). Second full run: changed=0 on all 3, apt refresh and
  join both skipped (repo unchanged, already Running) ✅. `ssh gavin@mon01 hostname` → mon01
  over MagicDNS, no -J ✅. Root/password SSH refused (step 3.2) ✅. Phase 3 done.
- 2026-12-10: Phase 3 open question (why inventory still uses IP + jump) 🟡 → ✅ after hint 2:
  on a fresh VM MagicDNS doesn't know `mon01` yet, so Ansible couldn't connect to install
  Tailscale (chicken-and-egg); the run would fail.
- 2026-12-10: Phase 4 start. Step 4.1 (node_exporter) quiz: Q33 Prometheus scrapes (pull) ✅,
  Q34 targets by Tailscale name ✅, Q35 systemd + own user (restart, boot, least privilege) ✅.
- 2026-12-10: Step 4.1 open question (what Prometheus records when app02 is down) ✅: scrape
  fails and it notices; push model = silence looks fine. Refined: it records `up=0` for that
  target; the Phase 5 HostDown rule (`up == 0` for 2m) turns that into an email.
- 2026-12-10: node_exporter role (v1.13.1, checksum-verified, systemd unit from a template):
  Gavin reports 2nd run changed=0, mon01 curls app01:9100 over Tailscale, SIGKILL → back to
  active ✅. Claude re-checked: `systemctl is-active node_exporter` active on all 3. Step 4.1
  done.
- 2026-12-10: Step 4.2 (docker) quiz: Q36 Compose = one file, easy upgrades ✅, Q37 ❌ (see
  re-test list).
- 2026-12-10: Step 4.2 open question (container DNS) 🟡: right that the container can't resolve
  app01. Fix: the full `.ts.net` name doesn't help (the housing DNS doesn't know it either, and
  it puts the tailnet name in the public repo); point the container at Tailscale's DNS with
  `dns: [100.100.100.100]` in compose.
- 2026-12-11: docker role (Docker's signed deb822 repo, mon01 only via a 2nd play on the
  `monitoring` group): 2nd run changed=0, hello-world OK, Compose v5.8.1. DNS test: default
  container → app01 NOT FOUND; `--dns 100.100.100.100` → resolves ✅. Step 4.2 done.
- 2026-12-11: Step 4.3 (Prometheus) quiz: Q38 named volume ✅, Q39 bind 127.0.0.1 ✅, Q40 Jinja2
  loop over inventory groups ✅.
- 2026-12-11: Step 4.3 open question (add app03 → scraped) 🟡: terraform apply (new VM, IP via
  agent → inventory) → ansible-playbook site.yml ✅. Missed the Prometheus side: play 2
  re-renders prometheus.yml with app03 → template changed → handler restarts Prometheus.
- 2026-12-11: monitoring role (Prometheus v3.16.0 in Compose, prometheus.yml rendered from
  inventory groups, promtool `validate:`, 127.0.0.1-only port, Tailscale DNS): 2nd run
  changed=0, all targets up, UI via `ssh -L 9090:localhost:9090` ✅. Step 4.3 done.
- 2026-12-11: Step 4.4 (Grafana) quiz: Q41 provisioning files ✅, Q42 admin password in
  ansible-vault ✅, Q43 `tailscale serve` (HTTPS, tailnet only, works on phone) ✅.
- 2026-12-11: Step 4.4 open question (edit a provisioned dashboard in the UI) ✅: changes
  don't live in the file, so they're lost; keep them as code. Detail: Grafana refuses to save
  provisioned dashboards (allowUiUpdates: false) → Export JSON → put it in the role → commit.
- 2026-12-11: Grafana 13.4.0 in the monitoring role (provisioned Prometheus data source +
  Node Exporter Full rev 46 with pinned checksum, admin password vaulted in a 0600 env file,
  ROOT_URL from `tailscale status`, `tailscale serve` → HTTPS on the tailnet): 2nd run
  changed=0, serve status good, Grafana loads at the tailnet HTTPS address ✅. Step 4.4 done.
- 2026-12-11: Step 4.5 (pve-exporter) quiz: Q44 separate prometheus@pve user + PVEAuditor ✅,
  Q45 on mon01 in Compose ✅, Q46 `m710q` via Tailscale DNS ✅.
- 2026-12-11: Step 4.5 open question (stolen read-only token) ✅: can read everything PVE
  shows, can't change anything; revoke + make a new one. Added: the API is only reachable over
  Tailscale (no port forwarding), and rotating = new token → `ansible-vault edit` → re-run.
- 2026-12-11: pve-exporter first run: m710q target down (HTTP 500). Logs: NameResolutionError
  for m710q. Cause: Alpine/musl + Docker's ndots:0 skips the tailnet search domain. Tested
  `--dns-option ndots:1` in a throwaway container → resolves. Fix: `dns_opt: [ndots:1]`.
- 2026-12-11: after `dns_opt: [ndots:1]`: 2nd run changed=0 on all 3, all 5 targets up incl.
  m710q ✅. Read-only prometheus@pve token documented in docs/07 (owner's answers + pasted
  permissions output). Step 4.5 done.
- 2026-12-11: Step 4.6 (Loki + Alloy) quiz: Q47 Promtail is EOL → Alloy ✅, Q48 Loki on
  127.0.0.1 + `tailscale serve` TCP 3100 ✅, Q49 few labels (host + unit) ✅.
- 2026-12-11: Step 4.6 open question (why push logs) 🟡: real time ✅. Missing: a metric is a
  current value (a missed scrape loses little), a log line is a one-time event that must not
  be lost or doubled; the agent next to the source tails it and saves its own position.
- 2026-12-11: Loki + alloy first run: Loki only listed app01, app02. mon01's Alloy log:
  "final error sending batch, no retries left, dropping data" for mon01:3100. `getent hosts
  mon01` on mon01 → its own IPv6/link-local addresses (+ 127.0.1.1 in /etc/hosts), so
  `curl mon01:3100` fails while its Tailscale IPv4 and 127.0.0.1 work. Fix: alloy pushes to
  127.0.0.1 on the monitoring host itself.
- 2026-12-11: after the 127.0.0.1 fix: Gavin reports all checks good (2nd run changed=0, test
  line visible in Grafana Explore). Claude re-checked: Loki hosts app01, app02, mon01; all 5
  Prometheus targets up. Step 4.6 done. Phase 4 done (all targets UP, logs from all hosts).
- 2026-12-12: Steps 5.1-5.2: alert rules + Alertmanager with Gmail. Test: stopped
  node_exporter on app02 → HostDown email after ~2.5 min, RESOLVED email after restart ✅.
- 2026-12-16: Step 5.3b quiz: 2/3 (see re-test list), open question (Grafana link shows why,
  not just what) ✅. email.tmpl copied from files/, mounted into the container, subject + html
  wired in with `{% raw %}`, Grafana link from the existing `grafana_url` fact. Test email
  shows the new layout ✅. Step 5.3b done.
- 2026-12-16: Step 5.4 quiz: 1/3 (see re-test list). Watchdog rule (`vector(1)`), own route +
  webhook receiver to healthchecks.io (check `mon01-watchdog`, period 1m, grace 5m, URL in
  vault). Check green; stopped Alertmanager → check went late → healthchecks.io email;
  restarted → green ✅. Phase 5 done. Next: Phase 6 (destroy + rebuild, final quiz).
- 2026-12-16: Gavin reports Phase 6 done (destroy + rebuild from scratch, final quiz) in another
  session; details weren't logged here. Lab finished.
