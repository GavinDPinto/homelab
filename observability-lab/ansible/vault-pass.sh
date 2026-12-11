#!/usr/bin/env bash
# Hands the Ansible Vault password to Ansible, straight from 1Password.
exec op read "op://Personal/homelab-ansible-vault/password"