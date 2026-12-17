#!/usr/bin/env bash
# Fenestra OS — master build. Run as root on an x86_64 Debian/Ubuntu host.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export FENESTRA_REPO="$REPO_ROOT"
export FENESTRA_ROOTFS="$REPO_ROOT/rootfs"
export FENESTRA_OUT="$REPO_ROOT/out"
export FENESTRA_CACHE="$REPO_ROOT/cache"
export DEBIAN_FRONTEND=noninteractive

if [ "$(id -u)" -ne 0 ]; then
  echo "build.sh: must run as root (sudo)" >&2
  exit 1
fi
if [ "$(uname -m)" != "x86_64" ]; then
  echo "build.sh: needs an x86_64 host for chroot (use GitHub Actions or an x86 PC)" >&2
  exit 1
fi

mkdir -p "$FENESTRA_OUT" "$FENESTRA_ROOTFS" "$FENESTRA_CACHE"

for step in 00-host 01-bootstrap 02-packages 03-branding 04-live; do
  echo
  echo "==================== $step ===================="
  bash "$REPO_ROOT/scripts/$step.sh"
done

ISO="$FENESTRA_OUT/fenestra-1.0-amd64.iso"
[ -f "$ISO" ] || { echo "build failed: $ISO missing" >&2; exit 1; }
echo
echo "DONE: $ISO ($(du -h "$ISO" | cut -f1))"
