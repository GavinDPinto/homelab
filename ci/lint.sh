#!/usr/bin/env bash
# Checks that need no secrets and no access to the homelab
set -euo pipefail
export TF_DATA_DIR=/tmp/terraform
export HOMELAB_VAULT_PASSWORD=unused

cd /homelab/terraform
terraform fmt -check -diff
terraform init -backend=false -input=false -lockfile=readonly
terraform validate

cd /homelab/ansible
ansible-playbook -i inventory-ci.ini site.yml --syntax-check
ansible-lint
