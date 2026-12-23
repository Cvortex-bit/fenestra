#!/usr/bin/env bash
# Structural and preflight verification for Fenestra OS (no VM boot needed).
# Usage:
#   bash verify.sh --preflight             # validate scripts, YAML, configs (fast, no root)
#   sudo bash verify.sh [path/to/iso]      # run preflight + full ISO inspection
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFLIGHT_ONLY=0
ISO="out/fenestra-1.0-amd64.iso"

if [ "${1:-}" = "--preflight" ]; then
  PREFLIGHT_ONLY=1
elif [ -n "${1:-}" ]; then
  ISO="$1"
fi

FAIL=0

pass() { echo "  OK   $1"; }
fail() { echo "  FAIL $1"; FAIL=1; }

run_preflight() {
  echo "== shell syntax (bash -n / sh -n) =="
  for f in "$REPO_ROOT"/build.sh "$REPO_ROOT"/verify.sh "$REPO_ROOT"/scripts/*.sh; do
    if bash -n "$f"; then
      pass "$(basename "$f")"
    else
      fail "$(basename "$f")"
    fi
  done
  for f in "$REPO_ROOT"/overlay/etc/profile.d/*.sh "$REPO_ROOT"/overlay/usr/lib/live/config/*; do
    [ -f "$f" ] || continue
    if sh -n "$f"; then
      pass "${f#"$REPO_ROOT"/}"
    else
      fail "${f#"$REPO_ROOT"/}"
    fi
  done

  echo "== Calamares YAML + sequence validation =="
  YAML_PY=""
  for cand in python3 /usr/bin/python3; do
    if command -v "$cand" >/dev/null && "$cand" -c "import yaml" >/dev/null 2>&1; then
      YAML_PY="$cand"
      break
    fi
  done
  if [ -n "$YAML_PY" ]; then
    if "$YAML_PY" - "$REPO_ROOT" <<'PY'
import sys, glob, os, yaml

root = sys.argv[1]
files = (
    [os.path.join(root, "overlay/etc/calamares/settings.conf")]
    + sorted(glob.glob(os.path.join(root, "overlay/etc/calamares/modules/*.conf")))
    + [os.path.join(root, "overlay/usr/share/calamares/branding/fenestra/branding.desc")]
)
ok = True
for path in files:
    try:
        with open(path, "r", encoding="utf-8") as fh:
            data = yaml.safe_load(fh)
        if not isinstance(data, dict):
            raise ValueError("top-level YAML must be a mapping")
        print(f"  OK   {os.path.relpath(path, root)}")
    except Exception as exc:
        print(f"  FAIL {os.path.relpath(path, root)}: {exc}")
        ok = False

settings_path = os.path.join(root, "overlay/etc/calamares/settings.conf")
with open(settings_path, "r", encoding="utf-8") as fh:
    settings = yaml.safe_load(fh)

for key in ("modules-search", "sequence", "branding", "prompt-install", "dont-chroot"):
    if key not in settings:
        print(f"  FAIL settings.conf missing required key: {key}")
        ok = False

exec_mods = []
for phase in settings.get("sequence", []):
    if isinstance(phase, dict) and "exec" in phase:
        exec_mods.extend(phase["exec"])

required_exec = {
    "partition", "mount", "unpackfs", "machineid", "fstab",
    "locale", "keyboard", "localecfg", "users", "networkcfg",
    "hwclock", "initramfs", "grubcfg", "bootloader",
    "shellprocess", "displaymanager", "umount",
}
missing = sorted(required_exec - set(exec_mods))
if missing:
    print(f"  FAIL settings.conf exec missing: {', '.join(missing)}")
    ok = False
else:
    print("  OK   settings.conf exec sequence complete")

branding_path = os.path.join(root, "overlay/usr/share/calamares/branding/fenestra/branding.desc")
with open(branding_path, "r", encoding="utf-8") as fh:
    branding = yaml.safe_load(fh)
for section in ("strings", "images", "style"):
    if not isinstance(branding.get(section), dict):
        print(f"  FAIL branding.desc missing mapping section: {section}")
        ok = False
    else:
        print(f"  OK   branding.desc has {section}:")

slideshow = branding.get("slideshow")
if slideshow:
    show_path = os.path.join(os.path.dirname(branding_path), slideshow)
    if os.path.isfile(show_path):
        print(f"  OK   Calamares slideshow exists ({slideshow})")
    else:
        print(f"  FAIL Calamares slideshow missing ({show_path})")
        ok = False

sys.exit(0 if ok else 1)
PY
    then
      :
    else
      FAIL=1
    fi
  else
    echo "  WARN python3-yaml not installed; skipping YAML validation"
  fi

  echo "== Plymouth & theme config sanity =="
  if grep -qE '(^|[^A-Za-z0-9_.])Text\(|\.Destroy\(|Plymouth\.Refresh\(' "$REPO_ROOT/overlay/usr/share/plymouth/themes/fenestra/fenestra.script"; then
    fail "fenestra.script contains invalid legacy Plymouth API calls"
  else
    pass "fenestra.script uses valid Plymouth API"
  fi
  if grep -q 'themes/fenestra/theme.txt' "$REPO_ROOT/scripts/04-live.sh"; then
    pass "04-live.sh activates Fenestra GRUB theme"
  else
    fail "04-live.sh does not activate Fenestra GRUB theme"
  fi
  for f in \
    "overlay/etc/skel/.config/kwinrc" \
    "overlay/etc/skel/.config/plasmarc" \
    "overlay/etc/skel/.config/plasma-org.kde.plasma.desktop-appletsrc" \
    "overlay/usr/share/grub/themes/fenestra/theme.txt" \
    "overlay/usr/share/plymouth/themes/fenestra/fenestra.plymouth" \
    "overlay/usr/share/applications/fenestra-winecfg.desktop" \
    "overlay/usr/share/applications/fenestra-winetricks.desktop"; do
    if [ -f "$REPO_ROOT/$f" ]; then
      pass "$f"
    else
      fail "$f missing"
    fi
  done
}

if [ "$PREFLIGHT_ONLY" = "1" ]; then
  run_preflight
  echo
  [ "$FAIL" = "0" ] && echo "PREFLIGHT: PASS" || { echo "PREFLIGHT: FAIL"; exit 1; }
  exit 0
fi

run_preflight

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

[ -f "$ISO" ] || { echo "verify: $ISO missing" >&2; exit 1; }
echo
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
check "usr/bin/plasmashell"                                            "KDE Plasma shell"
check "usr/bin/kwin_x11"                                               "KWin X11"
check "usr/bin/kwin_wayland"                                           "KWin Wayland"
check "usr/bin/sddm"                                                   "SDDM"
check "usr/bin/wireplumber"                                            "WirePlumber audio session manager"
check "usr/bin/kdialog"                                                "KDialog (winetricks GUI)"
check "usr/lib/wine/wine64"                                            "Wine64 loader"
check "usr/bin/calamares"                                              "Calamares installer"
check "usr/lib/systemd/systemd"                                        "systemd"
check "usr/share/plasma/look-and-feel/com.github.yeyushengfan258.Win11OS-dark" "Win11 Look&Feel"
check "usr/share/color-schemes/Win11OSDark.colors"                     "Win11 color scheme"
check "usr/share/icons/Win11"                                          "Win11 icons"
check "usr/share/plasma/plasmoids/menu.11.next/metadata.json"          "Menu 11 Next (Plasma 6)"
check "usr/share/sddm/themes/win11/Main.qml"                           "Win11 SDDM theme"
check "usr/share/wallpapers/Fenestra/contents/images/1920x1080.png"    "Fenestra wallpaper"
check "usr/share/plymouth/themes/fenestra/logo.png"                    "Plymouth logo"
check "usr/share/plymouth/themes/fenestra/fenestra.plymouth"           "Plymouth theme descriptor"
check "usr/share/plymouth/themes/fenestra/fenestra.script"             "Plymouth theme script"
check "etc/calamares/settings.conf"                                    "Calamares settings"
check "etc/calamares/modules/grubcfg.conf"                             "Calamares grubcfg module"
check "etc/calamares/modules/initramfs.conf"                           "Calamares initramfs module"
check "etc/calamares/modules/shellprocess.conf"                        "Calamares shellprocess module"
check "usr/share/calamares/branding/fenestra/branding.desc"            "Calamares branding"
check "usr/share/calamares/branding/fenestra/show.qml"                 "Calamares slideshow"
check "etc/os-release"                                                 "os-release"
check "etc/sddm.conf.d/00-fenestra.conf"                               "SDDM autologin/theme"
check "etc/xdg/kdeglobals"                                             "KDE default theme"
check "etc/xdg/kwinrc"                                                 "KWin default decoration"
check "etc/xdg/plasmarc"                                               "Plasma theme default"
check "etc/skel/.config/plasma-org.kde.plasma.desktop-appletsrc"       "Plasma Win11 panel layout"
check "etc/xdg/mimeapps.list"                                          ".exe -> Wine association"
check "usr/share/applications/fenestra-winecfg.desktop"                "Winecfg launcher"
check "usr/share/applications/fenestra-winetricks.desktop"             "Winetricks launcher"
check "usr/share/initramfs-tools"                                      "initramfs-tools"

echo "== extracted metadata =="
for f in etc/os-release etc/sddm.conf.d/00-fenestra.conf usr/share/plasma/plasmoids/menu.11.next/metadata.json; do
  unsquashfs -d "$WORK/root" -q -f "$WORK/fs.squashfs" "$f" 2>/dev/null || true
done
[ -f "$WORK/root/etc/os-release" ] && { echo "-- os-release:"; cat "$WORK/root/etc/os-release"; }
if [ -f "$WORK/root/usr/share/plasma/plasmoids/menu.11.next/metadata.json" ]; then
  if jq -e '."X-Plasma-API-Minimum-Version" == "6.0"' "$WORK/root/usr/share/plasma/plasmoids/menu.11.next/metadata.json" >/dev/null; then
    pass "Menu 11 Next declares Plasma 6 API"
  else
    fail "Menu 11 Next does not declare Plasma 6 API"
  fi
fi

echo "== ISO GRUB theme & boot config =="
xorriso -osirrox on -indev "$ISO" -extract /boot/grub/grub.cfg "$WORK/grub.cfg" 2>/dev/null || true
if [ -f "$WORK/grub.cfg" ] && grep -q '/boot/grub/themes/fenestra/theme.txt' "$WORK/grub.cfg"; then
  pass "grub.cfg loads Fenestra theme"
else
  fail "grub.cfg does not reference Fenestra theme"
fi
xorriso -indev "$ISO" -find /boot/grub/themes/fenestra -type f 2>/dev/null | grep -q 'background.png' \
  && pass "ISO includes GRUB theme background.png" \
  || fail "ISO missing GRUB theme background.png"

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
