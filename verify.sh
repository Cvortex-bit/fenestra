#!/usr/bin/env bash
# Structural verification of the produced ISO (no VM boot needed).
set -euo pipefail

ISO="${1:-out/fenestra-1.0-amd64.iso}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

[ -f "$ISO" ] || { echo "verify: $ISO missing" >&2; exit 1; }
echo "== ISO =="
ls -lh "$ISO"
sha256sum "$ISO"

echo "== xorriso volume + boot records =="
xorriso -indev "$ISO" -report_el_torito plain -report_system_area plain 2>/dev/null | grep -Ei 'Volume id|El Torito|boot|platform|Volume size|uDF|ISO' | head -20 || true

echo "== extracting squashfs =="
xorriso -osirrox on -indev "$ISO" -extract /live/filesystem.squashfs "$WORK/fs.squashfs" 2>/dev/null
unsquashfs -ll "$WORK/fs.squashfs" > "$WORK/list.txt"

check() { # path, label
  if grep -qE "squashfs-root/${1}( |\$| ->)" "$WORK/list.txt"; then
    echo "  OK   $2 ($1)"
  else
    echo "  FAIL $2 ($1)"; FAIL=1
  fi
}

echo "== rootfs contents =="
FAIL=0
check "usr/bin/plasmashell"            "KDE Plasma shell"
check "usr/bin/kwin_x11"               "KWin X11"
check "usr/bin/kwin_wayland"           "KWin Wayland"
check "usr/bin/sddm"                   "SDDM"
check "usr/lib/wine/wine64"            "Wine64 loader"
check "usr/bin/calamares"              "Calamares installer"
check "usr/lib/systemd/systemd"        "systemd"
check "usr/share/plasma/look-and-feel/com.github.yeyushengfan258.Win11OS-dark" "Win11 Look&Feel"
check "usr/share/color-schemes/Win11OSDark.colors"      "Win11 color scheme"
check "usr/share/icons/Win11"                           "Win11 icons"
check "usr/share/plasma/plasmoids/OnzeMenu"             "OnzeMenu start menu"
check "usr/share/sddm/themes/win11/Main.qml"            "Win11 SDDM theme"
check "usr/share/wallpapers/Fenestra/contents/images/1920x1080.png" "Fenestra wallpaper"
check "usr/share/plymouth/themes/fenestra/logo.png"     "Plymouth logo"
check "etc/calamares/settings.conf"                     "Calamares settings"
check "usr/share/calamares/branding/fenestra/branding.desc"   "Calamares branding"
check "etc/os-release"                                  "os-release"
check "etc/sddm.conf.d/00-fenestra.conf"                "SDDM autologin/theme"
check "etc/xdg/kdeglobals"                              "KDE default theme"
check "etc/xdg/mimeapps.list"                           ".exe -> Wine association"
check "usr/share/initramfs-tools"                        "initramfs-tools"

echo "== extracted metadata =="
for f in etc/os-release etc/sddm.conf.d/00-fenestra.conf etc/xdg/kdeglobals etc/calamares/settings.conf; do
  unsquashfs -d "$WORK/root" -q -f "$WORK/fs.squashfs" "$f" 2>/dev/null || true
done
[ -f "$WORK/root/etc/os-release" ] && { echo "-- os-release:"; cat "$WORK/root/etc/os-release"; }

echo "== initramfs contains live-boot + plymouth =="
xorriso -osirrox on -indev "$ISO" -extract /live/initrd.img "$WORK/initrd.img" 2>/dev/null
if lsinitramfs "$WORK/initrd.img" 2>/dev/null | grep -qE 'live|plymouth'; then
  echo "  OK   live/plymouth hooks present"
  lsinitramfs "$WORK/initrd.img" 2>/dev/null | grep -iE 'live|plymouth' | head -5
else
  echo "  WARN could not confirm live-boot/plymouth in initramfs"; FAIL=1
fi

echo "== ISO boot files =="
xorriso -indev "$ISO" -find / -type f 2>/dev/null | grep -E '\.efi$|vmlinuz|initrd\.img|filesystem\.squashfs' | head -20

echo
[ "$FAIL" = "0" ] && echo "VERIFY: PASS" || { echo "VERIFY: FAIL"; exit 1; }
