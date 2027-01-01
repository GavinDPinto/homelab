# 0004 — HCP Terraform for remote state

- **Date:** 2027-01-01
- **Status:** accepted

## Context

Terraform keeps track of what it created in a state file (`.tfstate`). Mine only existed on my laptop. I want GitHub Actions to run `terraform plan` and `terraform apply`, and its runners need the state file as well.

## Options considered

1. **Keep the file on my laptop:** nothing to set up, but GitHub Actions can't use it.
2. **Cloudflare R2** (file storage, using Terraform's S3 backend): would work, but isn't made for Terraform.
3. **HCP Terraform:** made by the same company as Terraform, which I'm already using, so the integration is well supported.

## Decision

Store the state in HCP Terraform, with the workspace set to **local execution**: HCP only stores and locks the state, and Terraform itself runs on my laptop (later also in GitHub Actions).

## Why

- The integration is well supported, since it's Terraform I'm using.
- GitHub Actions will be able to use the same state as my laptop.
- It's free.
- **Local execution**, because HCP can't reach my Proxmox, and I don't want outside services to have a way into my homelab.

## Consequences

- **Easier:** my laptop and GitHub Actions can share one state, and locking stops two runs from changing it at the same time.
- **Harder:** no real downside, maybe a slight inconvenience to renew the token once a year. I set a reminder before it expires.
- **Revisit:** if it stops being free.

Setup: [docs/08-hcp-terraform.md](../08-hcp-terraform.md)
