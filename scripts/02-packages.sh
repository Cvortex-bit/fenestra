#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

mount_chroot
trap umount_chroot EXIT

PKGS="$(cat "$REPO_ROOT"/packages/*.list | sed 's/#.*//' | awk 'NF' | tr '\n' ' ')"
echo "[02-packages] installing $(echo "$PKGS" | wc -w) packages (this is the long step)"

# GRUB postinst must never try to install a bootloader into this chroot.
rchroot "echo 'grub-pc grub-pc/install_devices_empty boolean true' | debconf-set-selections; echo 'grub-efi-amd64 grub-efi-amd64/install_devices_empty boolean true' | debconf-set-selections"
rchroot "apt-get update && GRUB_DISABLE_OS_PROBER=true apt-get install -y --no-install-recommends -o Dpkg::Options::='--force-confnew' $PKGS"

echo "[02-packages] locales"
rchroot "echo 'en_US.UTF-8 UTF-8' > /etc/locale.gen && locale-gen && update-locale LANG=en_US.UTF-8"

echo "[02-packages] cleaning apt cache"
rchroot "apt-get clean && rm -rf /var/lib/apt/lists/*"
echo "[02-packages] done"
