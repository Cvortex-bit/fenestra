#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

echo "[03-branding] overlay + assets"
cp -a "$REPO_ROOT/overlay/." "$ROOTFS/"

# --- generated images -------------------------------------------------------
WALL_DIR="$ROOTFS/usr/share/wallpapers/Fenestra/contents/images"
PLY_DIR="$ROOTFS/usr/share/plymouth/themes/fenestra"
CAL_LOGO="$ROOTFS/usr/share/calamares/branding/fenestra"
GRUB_THEME="$ROOTFS/usr/share/grub/themes/fenestra"
mkdir -p "$WALL_DIR" "$PLY_DIR" "$CAL_LOGO" "$GRUB_THEME" "$ROOTFS/usr/share/pixmaps"

rsvg-convert -w 1920 -h 1080 "$REPO_ROOT/assets/wallpaper.svg" -o "$WALL_DIR/1920x1080.png"
rsvg-convert -w 3840 -h 2160 "$REPO_ROOT/assets/wallpaper.svg" -o "$WALL_DIR/3840x2160.png"
rsvg-convert -w 256  -h 256  "$REPO_ROOT/assets/logo.svg"      -o "$PLY_DIR/logo.png"
rsvg-convert -w 128  -h 128  "$REPO_ROOT/assets/logo.svg"      -o "$CAL_LOGO/logo.png"
rsvg-convert -w 256  -h 256  "$REPO_ROOT/assets/logo.svg"      -o "$ROOTFS/usr/share/pixmaps/fenestra.png"
cp -f "$WALL_DIR/1920x1080.png" "$GRUB_THEME/background.png"
mkdir -p "$ROOTFS/boot/grub/themes/fenestra"
cp -f "$GRUB_THEME/background.png" "$ROOTFS/boot/grub/themes/fenestra/background.png"
cp -f "$GRUB_THEME/theme.txt" "$ROOTFS/boot/grub/themes/fenestra/theme.txt"

# --- theme sources ----------------------------------------------------------
echo "[03-branding] cloning theme repos"
fetch_repo "https://github.com/yeyushengfan258/Win11OS-kde.git"        "$CACHE/Win11OS-kde"
fetch_repo "https://github.com/yeyushengfan258/Win11-icon-theme.git"   "$CACHE/Win11-icon-theme"
fetch_repo "https://github.com/adhec/OnzeMenuKDE.git"                  "$CACHE/OnzeMenuKDE"
fetch_repo "https://github.com/syrupderg/win11-sddm-theme.git"         "$CACHE/win11-sddm-theme"

mkdir -p "$ROOTFS/tmp/themes"
cp -a "$CACHE/Win11OS-kde"      "$ROOTFS/tmp/themes/Win11OS-kde"
cp -a "$CACHE/Win11-icon-theme" "$ROOTFS/tmp/themes/Win11-icon-theme"
cp -a "$CACHE/OnzeMenuKDE"      "$ROOTFS/tmp/themes/OnzeMenuKDE"
cp -a "$CACHE/win11-sddm-theme" "$ROOTFS/tmp/themes/win11-sddm-theme"
chown -R 0:0 "$ROOTFS/tmp/themes"

echo "[03-branding] installing themes into rootfs"
mount_chroot
trap umount_chroot EXIT

rchroot "bash /tmp/themes/Win11OS-kde/install.sh"
rchroot "bash /tmp/themes/Win11-icon-theme/install.sh -d /usr/share/icons -n Win11 -t default -a"
rchroot "mkdir -p /usr/share/sddm/themes/win11 && cp -a /tmp/themes/win11-sddm-theme/. /usr/share/sddm/themes/win11/"

ONZE_ID="$(jq -r '.KPlugin.Id // empty' "$CACHE/OnzeMenuKDE/package/metadata.json" 2>/dev/null || true)"
[ -n "$ONZE_ID" ] || ONZE_ID="OnzeMenu"
echo "[03-branding] OnzeMenu plasmoid id=$ONZE_ID"
mkdir -p "$ROOTFS/usr/share/plasma/plasmoids/$ONZE_ID"
cp -a "$CACHE/OnzeMenuKDE/package/." "$ROOTFS/usr/share/plasma/plasmoids/$ONZE_ID/"

# --- KDE defaults -----------------------------------------------------------
LNF="com.github.yeyushengfan258.Win11OS-dark"
[ -d "$ROOTFS/usr/share/plasma/look-and-feel/$LNF" ] || LNF="com.github.yeyushengfan258.Win11OS-light"
SCHEME="Win11OSDark"
[ -f "$ROOTFS/usr/share/color-schemes/$SCHEME.colors" ] || SCHEME="Win11OSLight"
ICON="Win11"
[ -d "$ROOTFS/usr/share/icons/$ICON" ] || ICON="$(ls "$ROOTFS/usr/share/icons" | grep -i '^Win11' | head -1 || echo breeze)"
echo "[03-branding] look-and-feel=$LNF scheme=$SCHEME icons=$ICON"

mkdir -p "$ROOTFS/etc/skel/.config" "$ROOTFS/etc/xdg"
cat > "$ROOTFS/etc/xdg/kdeglobals" <<EOF
[KDE]
LookAndFeelPackage=$LNF
widgetStyle=Breeze

[General]
ColorScheme=$SCHEME
SingleClick=false
BrowserApplication=firefox-esr.desktop
TerminalApplication=konsole

[Icons]
Theme=$ICON
EOF
cp -f "$ROOTFS/etc/xdg/kdeglobals" "$ROOTFS/etc/skel/.config/kdeglobals"

cat > "$ROOTFS/etc/skel/.config/kwalletrc" <<'EOF'
[Wallet]
Enabled=false
First Use=false
EOF

# --- SDDM -------------------------------------------------------------------
SESSION=plasmax11
[ -f "$ROOTFS/usr/share/xsessions/plasmax11.desktop" ] || {
  if [ -f "$ROOTFS/usr/share/xsessions/plasma.desktop" ]; then SESSION=plasma; else SESSION=plasma; fi
}
echo "[03-branding] sddm autologin session=$SESSION"
mkdir -p "$ROOTFS/etc/sddm.conf.d"
cat > "$ROOTFS/etc/sddm.conf.d/00-fenestra.conf" <<EOF
[Theme]
Current=win11

[Autologin]
User=fenestra
Session=$SESSION
Relogin=false

[General]
Numlock=on
EOF

if [ -f "$ROOTFS/usr/lib/systemd/system/sddm.service" ]; then
  ln -sf /usr/lib/systemd/system/sddm.service "$ROOTFS/etc/systemd/system/display-manager.service"
fi

# --- Wine wiring ------------------------------------------------------------
echo "[03-branding] wine associations + aliases"
mkdir -p "$ROOTFS/etc/xdg"
cat > "$ROOTFS/etc/xdg/mimeapps.list" <<'EOF'
[Default Applications]
application/x-ms-dos-executable=wine.desktop;
application/x-msdownload=wine.desktop;
application/vnd.microsoft.portable-executable=wine.desktop;
application/x-msi=wine.desktop;
EOF
cp -f "$ROOTFS/etc/xdg/mimeapps.list" "$ROOTFS/etc/skel/.config/mimeapps.list"

# --- machine-id / cleanup ---------------------------------------------------
: > "$ROOTFS/etc/machine-id"
rm -rf "$ROOTFS/tmp/themes"
chmod 1777 "$ROOTFS/tmp"
echo "[03-branding] done"
