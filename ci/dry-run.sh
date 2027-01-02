#!/usr/bin/env bash
# Shows what Ansible would change on the VMs (HomelabCI vault)
set -euo pipefail
umask 077

op read 'op://HomelabCI/homelab-ci-ssh-key/private key?ssh-format=openssh' > ~/.ssh/id_homelab
HOMELAB_VAULT_PASSWORD=$(op read 'op://HomelabCI/homelab-ansible-vault/password')
export HOMELAB_VAULT_PASSWORD

cd /homelab/ansible
ansible-playbook -i inventory-ci.ini site.yml --check --diff
