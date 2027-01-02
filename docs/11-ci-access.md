# 11 — CI access to the homelab

- **Date:** 2027-01-01
- **Status:** done; used by the [PR checks](12-pr-checks.md)

## Why

- **GitHub's own runners, not one on the homelab.** This is a public repo, so a runner on the homelab could expose it to random people who make PRs and trigger workflows. GitHub's runners are also a fresh machine for each job, thrown away afterwards, so nothing bad can stay behind and affect later jobs.
- **Two levels of access.** Before I approve a run, CI can only look at the Proxmox host. Anything inside the VMs comes after I approve. Checks before approval run code nobody has reviewed yet, so their credentials should do as little damage as possible if that code is bad. Each level has its own tokens, so if one leaks I can revoke it without breaking the other.
- **Straight to the VMs over Tailscale.** Going through the Proxmox host would need a new user, SSH setup, etc., which is more complicated. With Tailscale I can limit what CI can do using tags. It's also safer: root on the host controls every VM, so CI has no login there.
- **No stored Tailscale key.** A stored key could leak and would need renewing. Instead, GitHub proves who it is on each run.

## The two levels

| | Before approval | After approval |
|---|---|---|
| Will be used for | lint, `terraform plan` | `ansible-playbook --check`, `terraform apply`, running the playbook |
| Tailscale tag | `tag:ci-plan` | `tag:ci` |
| Can reach | Proxmox API | Proxmox API, SSH on the VMs |
| 1Password vault | HomelabCIPlan | HomelabCI |
| Proxmox token | `terraform-plan@pve!ci` (read-only) | `terraform@pve!tf` |
| GitHub secrets stored in | the repo | the `production` environment |

Neither level can SSH into the Proxmox host. So the first Ansible run on a brand-new VM has to come from my laptop, because the VM isn't on Tailscale yet.

## 1. Read-only Proxmox token (shell)

On the host as root:

```bash
pveum user add terraform-plan@pve --comment "Read-only terraform plan for CI"
pveum acl modify / --users terraform-plan@pve --roles PVEAuditor    # built-in "look, don't touch" role
pveum user token add terraform-plan@pve ci --privsep 0              # prints the secret once
pveum user token permissions terraform-plan@pve ci                  # every permission should end in .Audit
```

No password and no expiry. Made the **HomelabCIPlan** vault and saved the secret there as **homelab-proxmox-plan-token**.

## 2. SSH key for the VMs

Generated in 1Password (HomelabCI → new SSH Key item → Ed25519) as **homelab-ci-ssh-key**, so the private key was never saved on my laptop. Only the public half is in the repo:

```bash
echo "$(op read 'op://HomelabCI/homelab-ci-ssh-key/public key') homelab-ci" > ssh-keys/ci.pub
```

The Ansible `base` role allows both keys in [ssh-keys/](../ssh-keys/) on the VMs. The Proxmox host doesn't have CI's key.

## 3. Tailscale rules (web UI)

*Access controls*, JSON editor. Anything not listed is blocked:

```json
"tagOwners": {
  "tag:homelab": ["autogroup:admin"],
  "tag:ci-plan": ["autogroup:admin"],
  "tag:ci":      ["autogroup:admin"],
},
"grants": [
  // My own devices can reach everything
  {"src": ["autogroup:member"], "dst": ["*"], "ip": ["*"]},

  // Metrics and logs between the VMs, and Proxmox metrics
  {"src": ["tag:homelab"], "dst": ["tag:homelab"], "ip": ["tcp:9100", "tcp:3100"]},
  {"src": ["tag:homelab"], "dst": ["<m710q Tailscale IP>"], "ip": ["tcp:8006"]},

  // CI: Proxmox API for both levels, SSH to the VMs only after approval
  {"src": ["tag:ci-plan", "tag:ci"], "dst": ["<m710q Tailscale IP>"], "ip": ["tcp:8006"]},
  {"src": ["tag:ci"], "dst": ["tag:homelab"], "ip": ["tcp:22"]},
],
```

Also added a `tests` section. Tailscale runs it on every save and refuses the change if, for example, CI could SSH into the Proxmox host.

## 4. Approval (GitHub website)

| Where | Setting |
|---|---|
| *Settings → Environments* | New environment `production`, with me as required reviewer. **Prevent self-review** off, or I couldn't approve my own runs. |
| *Settings → Actions → General* | Fork pull requests need approval for **all external contributors** |

## 5. Let GitHub join the tailnet (Tailscale web UI)

No Tailscale key is stored anywhere. GitHub gives each job a signed note saying which repo and what kind of run it is, and Tailscale checks it (workload identity).

*Settings → Trust credentials → Credential → OpenID Connect*, twice:

| Field | Before approval | After approval |
|---|---|---|
| Issuer | GitHub | GitHub |
| Subject | `repo:GavinDPinto@102555413/homelab@1472518856:pull_request` | `repo:GavinDPinto@102555413/homelab@1472518856:environment:production` |
| Scopes | Auth Keys → Write | Auth Keys → Write |
| Tags | `tag:ci-plan` | `tag:ci` |

The subject has to match exactly, including the ID numbers. To get the first part for a repo:

```bash
gh api repos/GavinDPinto/homelab/actions/oidc/customization/sub --jq .sub_claim_prefix
```

Each credential has a Client ID and an Audience, saved as GitHub secrets (step 8).

## 6. HCP Terraform tokens (web UI)

*gavin-org → Settings → API Tokens → Team Tokens*, two for the **owners** team:

| Description | Saved in 1Password as |
|---|---|
| `ci-plan` | HomelabCIPlan, `homelab-hcp-ci-plan-token` |
| `ci` | HomelabCI, `homelab-hcp-ci-token` |

- **Expiry:** 12 months, the least hassle to renew. Made on Jan 1, 2027, so they expire on **2028-01-01**, which is easy to remember.
- **The plan token can also change the state.** Ideally it could only read it, but the free tier doesn't come with that. It's fine, because VMs can't be destroyed with it: the plan level's Proxmox token is read-only, and the VMs have `prevent_destroy` on. Someone could still damage or delete the state with it, but PRs from strangers need my approval to run, and HCP keeps older state versions to roll back to.

## 7. 1Password service accounts (web UI)

*Developer → Directory → Other → Create a Service Account*. Each can only read one vault, and that can't be changed later:

| Service account | Reads only | Its token is saved in HomelabMe as |
|---|---|---|
| `homelab-ci-plan` | HomelabCIPlan | `homelab-sa-ci-plan` |
| `homelab-ci` | HomelabCI | `homelab-sa-ci` |

## 8. GitHub secrets

| Secret | Stored in |
|---|---|
| `TS_PLAN_CLIENT_ID`, `TS_PLAN_AUDIENCE`, `OP_PLAN_SERVICE_ACCOUNT_TOKEN` | the repo |
| `TS_CLIENT_ID`, `TS_AUDIENCE`, `OP_SERVICE_ACCOUNT_TOKEN` | the `production` environment, so jobs only get them after I approve |

The 1Password tokens went straight from 1Password to GitHub, without showing them:

```bash
op read -n 'op://HomelabMe/homelab-sa-ci-plan/credential' | gh secret set OP_PLAN_SERVICE_ACCOUNT_TOKEN
op read -n 'op://HomelabMe/homelab-sa-ci/credential' | gh secret set OP_SERVICE_ACCOUNT_TOKEN --env production
```

Everything else CI needs comes from its 1Password vault.

## Check

Each service account should list only its own vault:

```bash
OP_SERVICE_ACCOUNT_TOKEN="$(op read 'op://HomelabMe/homelab-sa-ci-plan/credential')" op vault list    # HomelabCIPlan
OP_SERVICE_ACCOUNT_TOKEN="$(op read 'op://HomelabMe/homelab-sa-ci/credential')" op vault list         # HomelabCI
```

A plan with only the before-approval credentials, run from `terraform/` on my laptop. Got "No changes":

```bash
source .env
(
  export OP_SERVICE_ACCOUNT_TOKEN="$(op read 'op://HomelabMe/homelab-sa-ci-plan/credential')"
  export TF_TOKEN_app_terraform_io="$(op read 'op://HomelabCIPlan/homelab-hcp-ci-plan-token/credential')"
  export PROXMOX_VE_API_TOKEN='terraform-plan@pve!ci='"$(op read 'op://HomelabCIPlan/homelab-proxmox-plan-token/credential')"
  terraform plan
)
```

What a real GitHub runner could reach, from a [throwaway test PR](https://github.com/GavinDPinto/homelab/pull/20):

| | Before approval | After approval |
|---|---|---|
| Proxmox API (`m710q:8006`) | open | open |
| SSH on `mon01` and `svc01` | blocked | open |
| SSH on `m710q` | blocked | blocked |
| Grafana (`mon01:443`) | not tested | blocked |

- [x] Both 1Password service accounts and the `ci-plan` HCP Terraform token used from a real workflow: [12 — PR checks](12-pr-checks.md)
- [ ] The `ci` HCP Terraform token used from a real workflow (needed for `terraform apply`)

## Problems hit and how I fixed them

| Problem | Fix |
|---|---|
| The after-approval job couldn't join the tailnet: `token exchange failed with status 403`. `TS_AUDIENCE` had an extra space at the end, from copying it. | Saved it again with `read -r a && gh secret set TS_AUDIENCE --env production --body "$a"; unset a`, because `read` drops spaces at the ends. Then re-ran the failed job. |
| Testing CI's SSH key in WSL failed with `UNPROTECTED PRIVATE KEY FILE`. My `ssh` is an alias for `ssh.exe`, and Windows sees files inside WSL as open to everyone. | Used `/usr/bin/ssh`, which skips the alias. |
