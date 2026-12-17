#!/usr/bin/env bash
# Shared helpers for Fenestra build stages. Source, do not execute.
set -euo pipefail

REPO_ROOT="${FENESTRA_REPO:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
ROOTFS="${FENESTRA_ROOTFS:-$REPO_ROOT/rootfs}"
OUT="${FENESTRA_OUT:-$REPO_ROOT/out}"
CACHE="${FENESTRA_CACHE:-$REPO_ROOT/cache}"
export DEBIAN_FRONTEND=noninteractive

mount_chroot() {
  mkdir -p "$ROOTFS"/{dev,dev/pts,proc,sys,run,tmp}
  mountpoint -q "$ROOTFS/dev"     || mount --bind /dev "$ROOTFS/dev"
  mountpoint -q "$ROOTFS/dev/pts" || mount --bind /dev/pts "$ROOTFS/dev/pts"
  mountpoint -q "$ROOTFS/proc"    || mount -t proc proc "$ROOTFS/proc"
  mountpoint -q "$ROOTFS/sys"     || mount -t sysfs sys "$ROOTFS/sys"
  mountpoint -q "$ROOTFS/run"     || mount --bind /run "$ROOTFS/run"
  cp -f /etc/resolv.conf "$ROOTFS/etc/resolv.conf"
  chmod 1777 "$ROOTFS/tmp"
}

umount_chroot() {
  for m in run dev/pts proc sys dev; do
    mountpoint -q "$ROOTFS/$m" && umount -lf "$ROOTFS/$m" 2>/dev/null || true
  done
}

rchroot() {
  chroot "$ROOTFS" env DEBIAN_FRONTEND=noninteractive LANG=C.UTF-8 HOME=/root bash -c "$1"
}

fetch_repo() {
  local url="$1" dest="$2"
  if [ ! -d "$dest/.git" ]; then
    rm -rf "$dest"
    git clone --depth 1 "$url" "$dest"
  fi
}
