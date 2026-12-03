# Progress

## Phases
- [x] Phase 0: Foundations (concepts + quiz), done 2026-12-03
- [ ] Phase 1: Prereqs (API token, cloud-init template, repo + .gitignore)
- [ ] Phase 2: Terraform (3 VMs)
- [ ] Phase 3: Ansible base + Tailscale
- [ ] Phase 4: Observability
- [ ] Phase 5: Email alerting
- [ ] Phase 6: Prove it (destroy + rebuild, final quiz)

## Decisions
- 2026-12-02: VMs use DHCP, not static IPs (server moves between housing and home)
- 2026-12-02: Control machine is WSL on the Windows laptop
- 2026-12-02: Email and env values go in gitignored files (repo is public)
- 2026-12-02: 3 VMs (~6 GB RAM total) fit on the 16 GB host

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

## Quiz answers to re-test
- 2026-12-03 Q5: picked `useradd gavin` as idempotent. It isn't: the 2nd run errors with
  "user already exists" even though the end result is the same. Idempotent = 2nd run succeeds
  AND changes nothing.

## Open questions
- Where to keep a private backup of terraform.tfstate (decide before Phase 2 apply)

## Session log
- 2026-12-02: Read the project plan, settled the 4 conflicts above. Phase 0 not started.
- 2026-12-03: Phase 0 part 1 (declarative vs procedural): 2/2 multiple choice right, open
  question ✅ (missed only the state file's role, covered in part 2).
- 2026-12-03: Phase 0 part 2 (state): 2/2 multiple choice right, open question 🟡 (got the
  problem; recovery options were new).
- 2026-12-03: Phase 0 part 3 (idempotency): 1/2 multiple choice (missed Q5 useradd), open
  question ✅. Phase 0 done. Next: Phase 1.
