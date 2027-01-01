#!/usr/bin/env bash
# Hands the Ansible Vault password to Ansible: from the environment if it's set
# (container, CI), otherwise straight from 1Password.
if [ -n "$HOMELAB_VAULT_PASSWORD" ]; then
  printf '%s\n' "$HOMELAB_VAULT_PASSWORD"
else
  exec op read "op://HomelabCI/homelab-ansible-vault/password"
fi