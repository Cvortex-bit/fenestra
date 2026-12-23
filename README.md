# Fenestra OS 1.0 "Casement"

A Linux desktop with a Windows 11 surface and Win32 app support. Debian 13 (trixie) amd64 base, KDE Plasma 6, live/installable hybrid BIOS+UEFI ISO built on GitHub Actions.

## What's in the ISO

- **Debian 13 trixie amd64**, non-free firmware (Intel/Realtek/others), NetworkManager, PipeWire/WirePlumber/PulseAudio, BlueZ/Bluedevil Bluetooth.
- **Windows 11 look**: `Win11OS-kde` (Win11 Aurorae titlebars with right-side window buttons, Plasma desktoptheme, color schemes, look-and-feel), `Win11-icon-theme`, `menu-11-next` (native Plasma 6 Win11-style Start menu, centered taskbar), `win11-sddm-theme` (Qt6 login screen), custom Fenestra wallpaper + logo + GRUB theme.
- **Win32 app compatibility**: Wine (`wine64` + `wine32:i386`), `winetricks` (+ GUI via `kdialog`), `fonts-wine`, `wine-binfmt`, 32/64-bit Mesa Vulkan drivers, `.exe`/`.msi` → Wine MIME association, `cmd`/`winver`/`regedit`/`winecfg` shell aliases, and app-menu launchers.
- **Installer**: Calamares 3.3 branded for Fenestra (`/etc/calamares`, slideshow, desktop icon "Install Fenestra OS"), runs the full Debian install sequence (`fstab`, `locale`, `keyboard`, `localecfg`, `users`, `initramfs`, `grubcfg`, `bootloader`, `shellprocess`, `displaymanager`, `umount`) and strips live-only passwordless sudo/autologin on installed targets.
- **Live boot**: `live-boot` + `live-config` (user `fenestra`, autologin, passwordless sudo in live session only), plymouth Fenestra splash, GRUB menu with normal / nomodeset / verbose entries.
- **Boot**: hybrid BIOS + UEFI via `grub-mkrescue`; volume label `FENESTRA_OS`.
- **Not included**: persistent live storage / Tails-style amnesia config, Secure Boot signing of the ISO itself (installer target gets `shim-signed` + `grub-efi-amd64`), no proprietary GPU drivers beyond Debian firmware.

## Build (GitHub Actions)

Push to `main` or run the workflow manually:

```bash
gh workflow run build.yml --repo Cvortex-bit/fenestra
gh run watch --repo Cvortex-bit/fenestra
gh run download --repo Cvortex-bit/fenestra -n fenestra-1.0-amd64-iso -D out
```

`out/fenestra-1.0-amd64.iso` is provided uncompressed in the artifact along with `SHA256SUMS`. Build logs are in the `build-logs` artifact.

## Build locally (x86_64 root, ~30 GB free)

```bash
sudo apt-get install -y debootstrap squashfs-tools xorriso mtools dosfstools \
  grub-pc-bin grub-efi-amd64-bin grub2-common isolinux syslinux-common \
  genisoimage librsvg2-bin ca-certificates git curl jq xz-utils
sudo bash build.sh
sudo bash verify.sh out/fenestra-1.0-amd64.iso
```

Stages run in order from `scripts/`: `00-host` (host tools), `01-bootstrap` (debootstrap trixie + i386 arch), `02-packages` (`packages/*.list`), `03-branding` (clone/install themes, images, KDE/SDDM/Wine config, Calamares), `04-live` (initramfs, squashfs zstd, grub-mkrescue).

## Using the ISO

- Boot in a VM (QEMU/VirtualBox/VMware) with 4 GB RAM, 2+ vCPU, 30 GB disk, UEFI or BIOS.
- Live desktop logs in as `fenestra` automatically; `sudo` is passwordless for that live session.
- Run **Install Fenestra OS** (desktop icon or menu) to install with Calamares. Choose the target disk; on reboot remove the ISO.
- For Win32 apps: double-click `.exe` (Wine association), or `wine app.exe`; run `winetricks` for runtimes like dotnet/vcrun.
- **Safe graphics** GRUB entry adds `nomodeset` if the desktop does not start.

## Repo layout

```
build.sh                 orchestration
verify.sh                ISO structural checks (xorriso + unsquashfs + lsinitramfs)
scripts/00-host.sh       host build deps
scripts/01-bootstrap.sh  debootstrap trixie amd64, add i386
scripts/02-packages.sh   install packages/*.list into rootfs
scripts/03-branding.sh   images, themes, KDE/SDDM/Wine, Calamares, machine-id
scripts/04-live.sh       initramfs, squashfs, grub-mkrescue, ISO
packages/*.list          package manifests
overlay/                 files copied into rootfs (os-release, configs, overlay UI)
assets/                  wallpaper.svg, logo.svg
.github/workflows/build.yml
```

## Known caveats

- Not boot-tested in CI: the workflow verifies file structure only, not a full desktop boot (no KVM on hosted runners). Boot the ISO in a VM to validate graphics/SDDM/Wine.
- Run `bash verify.sh --preflight` for fast local checks (shell syntax, Calamares YAML/sequence, Plymouth/GRUB config) without building an ISO.
- Upstream theme repositories (`Win11OS-kde`, `Win11-icon-theme`, `menu-11-next`, `win11-sddm-theme`) are pinned to verified commit SHAs in `scripts/03-branding.sh` and cached in GitHub Actions.
- ISO size is dominated by KDE, firmware, Firefox ESR, Wine32/i386 + Vulkan, Calamares, and GRUB; expect a ~2 GB artifact.
