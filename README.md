# Fenestra OS 1.0 "Casement"

A Linux desktop with a Windows 11 surface and Win32 app support. Debian 13 (trixie) amd64 base, KDE Plasma 6, live/installable hybrid BIOS+UEFI ISO built on GitHub Actions.

## What's in the ISO

- **Debian 13 trixie amd64**, non-free firmware (Intel/Realtek/others), NetworkManager, PipeWire/Pulse via Plasma.
- **Windows 11 look**: `Win11OS-kde` (Win11 Aurorae titlebars, Plasma desktoptheme, color schemes, look-and-feel), `Win11-icon-theme` (Start menu + system icons), `OnzeMenuKDE` (Win11-style Start menu), `win11-sddm-theme` (login screen), custom Fenestra wallpaper + logo.
- **Win32 app compatibility**: Wine (`wine64` + `wine32:i386`), `winetricks`, `.exe` → Wine MIME association, `cmd`/`winver`/`regedit` shell aliases. Windows-style desktop icons for apps via Wine's `wine.desktop`.
- **Installer**: Calamares branded for Fenestra (`/etc/calamares`, desktop icon "Install Fenestra OS"), unpacks the live squashfs to disk and installs GRUB (BIOS + UEFI).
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
- The Win11 SDDM theme and OnzeMenu are upstream Plasma projects pulled at build time (HEAD); if upstream changes its layout, `verify.sh` will flag missing paths.
- ISO size is dominated by KDE, firmware, Firefox ESR, Wine32/i386, Calamares, and GRUB; expect a multi-GB artifact.
