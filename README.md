# eac-ubuntu-nvidia

![eac-ubuntu-nvidia banner](assets/banner.svg)

> **English** | [Español](README.es.md)

Guided, bilingual (**English / Español**) setup script to configure **Easy Anti-Cheat Linux v2 (Fortnite)** on **Ubuntu, Zorin OS, Linux Mint, Pop!_OS, and Debian** systems with **NVIDIA GPUs** and **UEFI Secure Boot**.

---

## Why This Exists

While Arch/CachyOS users have dedicated signed EAC kernels (`linux-cachyos-eac`), Debian/Ubuntu-based users with NVIDIA GPUs run into three common roadblocks when enabling EAC Linux v2:

1. **Missing GRUB integrity flags** (`lockdown=integrity`, `iommu.passthrough=0`, `kexec` disabled, BPF LSM).
2. **Secure Boot rejecting local DKMS NVIDIA modules** (`modprobe: ERROR: could not insert 'nvidia': Key was rejected by service`), even when Canonical pre-signed modules are available.
3. **Silent boot freezes with hidden GRUB** (`GRUB_TIMEOUT=0`) and volatile logs, leaving users stuck without a fallback kernel.

This script diagnoses your hardware automatically, explains every change in plain language, backs up your GRUB config, and pairs EAC v2 with **Canonical-signed NVIDIA drivers**.

---

## Supported Systems

- **Distributions:** Ubuntu 24.04+, Zorin OS 18+, Linux Mint 22+, Pop!_OS, Debian (with GRUB + `apt`)
- **GPUs:** NVIDIA (Pascal / Turing / Ampere / Ada) + Hybrid AMD/Intel laptops
- **Requirements:** UEFI **Secure Boot enabled** and **TPM 2.0** active in BIOS

---

## Quick Start

```bash
git clone https://github.com/Acourd/eac-ubuntu-nvidia.git
cd eac-ubuntu-nvidia
chmod +x setup-eac-nvidia.sh
sudo ./setup-eac-nvidia.sh
```

### Safe Preview (Dry-Run)
Inspect your system and see exactly what would be changed without touching any files:

```bash
./setup-eac-nvidia.sh --dry-run
```

### Uninstall / Revert GRUB Changes
```bash
sudo ./setup-eac-nvidia.sh --uninstall
```

---

## Which NVIDIA Driver Should I Choose?

| Branch | Status with EAC + Secure Boot | Notes |
| :--- | :--- | :--- |
| **`580` (Recommended)** | **Stable** | Long-term production branch with official Canonical pre-signed `linux-modules-nvidia-580-*` packages across kernels (e.g. `6.17` and `7.0`). |
| **`595`** | Caution | May lack pre-signed modules for secondary kernels or trigger DRM memory allocation issues (`NvKmsKapiMemory`) under `iommu.passthrough=0` on some hybrid laptops. |
| **`570` / `550`** | Fallback | Good fallback if `580` is not packaged in your distro release. |

---

## Post-Reboot Verification

After rebooting, confirm everything is active:

```bash
nvidia-smi                                  # Must show your NVIDIA GPU
mokutil --sb-state                          # Must show: SecureBoot enabled
cat /sys/kernel/security/lockdown           # Must show: [integrity]
cat /proc/sys/kernel/kexec_load_disabled    # Must return: 1
```

### Practical (No-MOK) vs. Advanced (MOK) — Important Note
- **Guided Mode (`--guided`, default):** Always prefers **Ubuntu/Canonical pre-signed modules** and removes conflicting unsigned DKMS modules. **Advantage:** zero blue BIOS screens on reboot. It also leaves your GRUB timeout/menu visibility and systemd journal persistence untouched. If your kernel has no pre-signed package, Guided Mode warns you instead of auto-triggering MOK.
- **Experimental Mode (`--experimental`):** Lets you opt into **MOK key enrollment** (`MOK.der` copied to `/boot/efi/MOK.der`) if you run custom/newer kernels without pre-signed packages, as well as optional GRUB 3s menu visibility and persistent journal logs (`/var/log/journal`). **Advantage:** once enrolled in UEFI, future DKMS builds work automatically with Secure Boot — **Warning:** requires navigating the blue `MOK Management` screen on reboot:
  - Choose **Enroll MOK** → **Continue** → **Yes** → enter the temporary password you created → **Reboot**.
  - If your firmware only shows **Enroll key from disk** vs **Enroll hash from disk**: pick **Enroll key from disk** → **EFI** → **`MOK.der`** (never `hash`).

---

## Kernel Updates & Removing Problematic Kernels (Collateral Risks)

Canonical pre-signed modules (`linux-modules-nvidia-<branch>-<kver>`) are built **per kernel version**, not as one universal signature for every kernel. If a system update installs a newer kernel before its matching `linux-modules-nvidia-*` package is available (or if you install a custom/mainline kernel), Secure Boot will reject unsigned NVIDIA modules (`Key was rejected by service`) and you can lose GPU acceleration or display output on that kernel.

### 1. Check which kernels have a Canonical-signed NVIDIA module
```bash
uname -r                                  # Currently running kernel
ls /boot/vmlinuz-*                        # All installed kernels
dpkg -l | grep linux-modules-nvidia       # Signed NVIDIA module packages installed
```

### 2. Collateral risks before removing a kernel
- **Never remove the currently running kernel (`uname -r`)** or the **last working kernel** on the system; doing so can leave your PC unbootable.
- **Don't delete `/boot` files manually** (`rm /boot/...`): always use `apt` so `initramfs` and GRUB entries stay consistent.
- **Beware of `apt autoremove`:** if you just booted into a brand-new kernel whose NVIDIA driver failed, `autoremove` might try to remove the older working fallback kernel unless you protect or boot back into it first.
- **Keep `/boot` free space healthy:** orphaned kernels can fill `/boot` and cause future `initramfs` or driver updates to fail halfway.

### 3. Safe way to recover and remove an unsigned/problematic kernel
1. Reboot and select your **previous working kernel** in GRUB (**Advanced options for Ubuntu/Zorin**).
2. Confirm `nvidia-smi` works in that fallback kernel.
3. Only after verifying the fallback kernel boots cleanly, remove the problematic kernel version and refresh GRUB:
   ```bash
   sudo apt purge linux-image-<problematic-version> linux-headers-<problematic-version>
   sudo update-grub
   ```

---

## License

MIT License — see [LICENSE](LICENSE).
