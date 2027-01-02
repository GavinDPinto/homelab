# Endpoint and API token come from environment variables (see .env):
# PROXMOX_VE_ENDPOINT and PROXMOX_VE_API_TOKEN
provider "proxmox" {
  insecure = true # Proxmox uses a self-signed certificate (like curl -k)
}
