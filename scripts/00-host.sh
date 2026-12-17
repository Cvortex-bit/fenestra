#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

echo "[00-host] installing build tools"
apt-get update -qq
apt-get install -y -qq --no-install-recommends \
  debootstrap \
  initramfs-tools-core \
  squashfs-tools \
  xorriso \
  mtools \
  dosfstools \
  grub-pc-bin \
  grub-efi-amd64-bin \
  grub2-common \
  isolinux \
  syslinux-common \
  genisoimage \
  librsvg2-bin \
  ca-certificates \
  git \
  curl \
  jq \
  xz-utils \
  qemu-utils
