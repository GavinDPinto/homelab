# 06 — Cloud-init template

- **Date:** 2026-12-03
- **Status:** done

## Why

Terraform makes the [observability lab](../observability-lab/) VMs by cloning one template (Phase 1). A template is a VM that's never started, only copied. On each clone's first boot, cloud-init sets it up (user, SSH key, network) from settings Proxmox hands it.

- **Debian 13**, since it's a lighter distro than Ubuntu (smaller image, fewer default packages, no snaps).
- **genericcloud image**, since it uses the cloud kernel build and is smaller: it leaves out drivers for physical hardware that VMs don't have. If a VM ever needs real hardware passed in (USB drive, iGPU), use the "generic" image for that one instead.
- **Latest image** (`trixie/latest/`), since it may update from now on; a rebuild just gets the newest one. Trade-off: a rebuild might get a different image than the one I tested. To keep rebuilds identical, use a dated build folder instead of `latest/`.
- The template itself never updates (it's what was downloaded on the day). Clones still get patched: Proxmox's cloud-init option `ciupgrade` is on by default, so each clone runs a package upgrade on first boot.
- **VM ID 9000**: high number to keep templates apart from real VMs.
- **qemu-guest-agent is not in the image.** cloud-init installs it on each clone's first boot from a snippet (step 3), so nothing is installed into the template by hand.

## 1. Download the image (host, as root)

`/var/lib/vz` is where the `local` storage lives; `import/` is Proxmox's folder for disk images waiting to be imported.

```bash
mkdir -p /var/lib/vz/import && cd /var/lib/vz/import
wget https://cloud.debian.org/images/cloud/trixie/latest/debian-13-genericcloud-amd64.qcow2
```

Check the download isn't corrupted or tampered with (Debian publishes a fingerprint of each file):

```bash
wget https://cloud.debian.org/images/cloud/trixie/latest/SHA512SUMS
sha512sum -c --ignore-missing SHA512SUMS
# debian-13-genericcloud-amd64.qcow2: OK
```

## 2. Build the template (host, as root)

⚠️ Don't start the VM before `qm template`. Booting runs cloud-init once and gives the VM its own identity (machine ID, SSH host keys), which every clone would then share.

```bash
qm create 9000 --name debian13-template --memory 1024 --cores 1 --ostype l26 --net0 virtio,bridge=vmbr0 --scsihw virtio-scsi-pci --agent enabled=1
qm set 9000 --scsi0 local-lvm:0,import-from=/var/lib/vz/import/debian-13-genericcloud-amd64.qcow2
qm set 9000 --ide2 local-lvm:cloudinit
qm set 9000 --boot order=scsi0
qm set 9000 --serial0 socket --vga serial0
qm template 9000
```

What each line does:

| Command | What it does |
|---|---|
| `qm create 9000 ...` | Makes an empty VM: name, placeholder RAM/CPU (Terraform sets the real values per clone), Linux OS type (`l26`), virtio network card on `vmbr0`, virtio SCSI disk controller, guest agent option on (`1` = on) |
| `--scsi0 local-lvm:0,import-from=...` | Copies the `.qcow2` file into a real VM disk on `local-lvm` (`0` = keep the image's own size, 3G; Terraform can grow it per clone) |
| `--ide2 local-lvm:cloudinit` | Adds the small virtual CD-ROM Proxmox uses to hand settings to cloud-init |
| `--boot order=scsi0` | Boot only from the imported disk (skips checking the CD-ROM) |
| `--serial0 socket --vga serial0` | Serial console as the display, which cloud images expect |
| `qm template 9000` | Locks the VM as a template: can't be started, only cloned |

Storage: the `.qcow2` is a file, so it sits on `local` (dir). The VM's disk goes on `local-lvm` (lvmthin, for VM disks; thin = only uses the space actually written).

## 3. Guest-agent snippet (host, as root)

The cloud image has no qemu-guest-agent (the helper that tells Proxmox a VM's IP, which is how Terraform learns the DHCP addresses). Each VM installs it on first boot from this small cloud-init **vendor-data** file. Vendor data is merged on top of the user data Proxmox generates (user, SSH key, DHCP), so those stay.

Why the file is put on the host by hand instead of Terraform uploading it: it was simpler than setting up a new Linux user with sudo for Terraform to do it via SSH, and that Linux user setup would be manual setup anyway, so avoiding manual steps as a whole wouldn't be achieved either way. Terraform could also upload the file over SSH logging in as root, but that's not very secure, since root access should be avoided when possible. This way Terraform never needs SSH to the host, only the API token.

Turn on the "snippets" content type for `local`. `--content` **replaces** the whole list, so keep the existing types:

```bash
pvesm set local --content iso,vztmpl,backup,import,snippets
mkdir -p /var/lib/vz/snippets
```

Create the snippet (everything between `<<'EOF'` and `EOF` goes into the file):

```bash
cat > /var/lib/vz/snippets/qemu-guest-agent.yaml <<'EOF'
#cloud-config
packages:
  - qemu-guest-agent
runcmd:
  - systemctl start qemu-guest-agent
EOF
```

| Line | What it does |
|---|---|
| `#cloud-config` | Marks the file as cloud-init config (ignored without this exact first line) |
| `packages:` | Installs these with apt on first boot |
| `runcmd:` → `systemctl start` | Starts the agent on this first boot; on later boots Debian starts it automatically when the VM's agent option is on |

Terraform refers to it as `local:snippets/qemu-guest-agent.yaml` (`vendor_data_file_id` in `observability-lab/terraform/vms.tf`).

## Check

```bash
qm config 9000
```

Should include (other lines left out; the `net0` line has a MAC address, which stays out of this public repo):

```
agent: enabled=1
boot: order=scsi0
ide2: local-lvm:vm-9000-cloudinit,media=cdrom
name: debian13-template
scsi0: local-lvm:base-9000-disk-0,size=3G
serial0: socket
template: 1
vga: serial0
```

The disk is called `base-...` instead of `vm-...` once it's a template (read-only master disk).

Snippet:

```bash
grep -A4 '^dir: local' /etc/pve/storage.cfg     # content line includes snippets
cat /var/lib/vz/snippets/qemu-guest-agent.yaml  # the 5 lines above
```

After Terraform creates a VM, inside it: `systemctl is-active qemu-guest-agent` → `active`.

## Problems hit and how I fixed them

| Problem | Fix |
|---|---|
| None | |
