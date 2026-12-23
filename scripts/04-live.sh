#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

ISO="$OUT/fenestra-1.0-amd64.iso"
ISODIR="$CACHE/isodir"
LOG="$CACHE/initramfs.log"

echo "[04-live] rebuilding initramfs with live-boot + plymouth"
mount_chroot
trap umount_chroot EXIT

mkdir -p "$ROOTFS/etc/initramfs-tools/conf.d"
cat > "$ROOTFS/etc/initramfs-tools/conf.d/fenestra.conf" <<'EOF'
MODULES=most
RESUME=none
EOF

if ! rchroot "update-initramfs -c -k all" > "$LOG" 2>&1; then
  tail -40 "$LOG"
  exit 1
fi
tail -5 "$LOG" || true
KERNEL="$(ls "$ROOTFS/boot"/vmlinuz-* | sort -V | tail -1)"
INITRD="$(ls "$ROOTFS/boot"/initrd.img-* | sort -V | tail -1)"
echo "[04-live] kernel=$(basename "$KERNEL") initrd=$(basename "$INITRD")"

echo "[04-live] stripping rootfs before squash"
rchroot "apt-get clean; rm -rf /var/lib/apt/lists/* /var/cache/apt/archives/*.deb /tmp/* /var/tmp/* /root/.bash_history /var/cache/debconf/*-old"
: > "$ROOTFS/etc/machine-id"
: > "$ROOTFS/etc/resolv.conf"

umount_chroot
trap - EXIT
rm -rf "$ROOTFS"/proc/* "$ROOTFS"/sys/* "$ROOTFS"/run/* "$ROOTFS"/tmp/* 2>/dev/null || true
find "$ROOTFS/dev" -mindepth 1 -maxdepth 1 -exec rm -rf {} + 2>/dev/null || true

echo "[04-live] staging ISO tree"
rm -rf "$ISODIR"
mkdir -p "$ISODIR/live" "$ISODIR/boot/grub/themes/fenestra" "$ISODIR/.disk"
cp -f "$KERNEL" "$ISODIR/live/vmlinuz"
cp -f "$INITRD" "$ISODIR/live/initrd.img"

# Copy Fenestra GRUB theme assets into the live ISO as well
cp -f "$ROOTFS/usr/share/grub/themes/fenestra/"* "$ISODIR/boot/grub/themes/fenestra/"

echo "Fenestra OS 1.0 \"Casement\" - amd64 Live / Install ISO" > "$ISODIR/.disk/info"
echo "Debian GNU/Linux 13 (trixie) - amd64"                 > "$ISODIR/.disk/base_installable"
printf 'Fenestra OS 1.0 "Casement" - %s\n' "$(date -u +%Y-%m-%d)" > "$ISODIR/.disk/mkisofs"
printf 'Fenestra OS\n' > "$ISODIR/.disk/fenestra"

cat > "$ISODIR/boot/grub/grub.cfg" <<'EOF'
set default=0
set timeout=10

insmod all_video
insmod gfxterm
insmod gfxmenu
insmod png
insmod part_gpt
insmod part_msdos
insmod fat
insmod iso9660
insmod ext2

if [ -f "$prefix/fonts/unicode.pf2" ]; then
    loadfont "$prefix/fonts/unicode.pf2"
elif [ -f /boot/grub/fonts/unicode.pf2 ]; then
    loadfont /boot/grub/fonts/unicode.pf2
fi

set gfxmode=auto
terminal_output gfxterm
set menu_color_normal=white/black
set menu_color_highlight=black/light-gray

if [ -f /boot/grub/themes/fenestra/theme.txt ]; then
    set theme=/boot/grub/themes/fenestra/theme.txt
    export theme
fi

menuentry "Fenestra OS 1.0 — Live desktop (autologin)" {
    linux /live/vmlinuz boot=live components quiet splash plymouth.ignore-serial-consoles live-config.username=fenestra live-config.locales=en_US.UTF-8 live-config.timezone=UTC
    initrd /live/initrd.img
}

menuentry "Fenestra OS 1.0 — Safe graphics (nomodeset)" {
    linux /live/vmlinuz boot=live components quiet splash nomodeset plymouth.ignore-serial-consoles live-config.username=fenestra live-config.locales=en_US.UTF-8 live-config.timezone=UTC
    initrd /live/initrd.img
}

menuentry "Fenestra OS 1.0 — Troubleshooting (verbose boot)" {
    linux /live/vmlinuz boot=live components noquiet plymouth.ignore-serial-consoles live-config.username=fenestra live-config.locales=en_US.UTF-8 live-config.timezone=UTC
    initrd /live/initrd.img
}

menuentry "Boot from local disk (UEFI)" {
    exit
}
EOF

echo "[04-live] mksquashfs (zstd, this takes a few minutes)"
T0=$(date +%s)
mksquashfs "$ROOTFS" "$ISODIR/live/filesystem.squashfs" \
  -comp zstd -Xcompression-level 15 -b 1M -noappend -no-progress \
  -no-xattrs -quiet
echo "[04-live] squashfs done in $(( $(date +%s) - T0 ))s: $(du -h "$ISODIR/live/filesystem.squashfs" | cut -f1)"

echo "[04-live] grub-mkrescue -> $ISO"
rm -f "$ISO"
grub-mkrescue -o "$ISO" "$ISODIR" -- -volid FENESTRA_OS 2>&1 | tail -5

ls -lh "$ISO"
df -h "$OUT" | tail -1
