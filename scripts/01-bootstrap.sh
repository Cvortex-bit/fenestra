#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

if [ ! -x "$ROOTFS/bin/bash" ]; then
  echo "[01-bootstrap] debootstrap trixie amd64"
  rm -rf "$ROOTFS"
  mkdir -p "$ROOTFS"
  debootstrap --arch=amd64 --variant=minbase trixie "$ROOTFS" https://deb.debian.org/debian
else
  echo "[01-bootstrap] rootfs already present, reusing"
fi

cat > "$ROOTFS/etc/apt/sources.list" <<'EOF'
deb http://deb.debian.org/debian trixie main contrib non-free non-free-firmware
deb http://deb.debian.org/debian trixie-updates main contrib non-free non-free-firmware
deb http://deb.debian.org/debian-security trixie-security main contrib non-free non-free-firmware
EOF

mount_chroot
trap umount_chroot EXIT
rchroot "dpkg --add-architecture i386 && apt-get update"
echo "[01-bootstrap] done"
