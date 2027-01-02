#!/usr/bin/env bash
# terraform plan with read-only Proxmox access (HomelabCIPlan vault)
set -euo pipefail
export TF_DATA_DIR=/tmp/terraform

proxmox_token=$(op read 'op://HomelabCIPlan/homelab-proxmox-plan-token/credential')
hcp_token=$(op read 'op://HomelabCIPlan/homelab-hcp-ci-plan-token/credential')
export PROXMOX_VE_ENDPOINT='https://m710q:8006/'
export PROXMOX_VE_API_TOKEN="terraform-plan@pve!ci=$proxmox_token"
export TF_TOKEN_app_terraform_io="$hcp_token"

cd /homelab/terraform
terraform init -input=false -lockfile=readonly
terraform plan -input=false -lock-timeout=2m
