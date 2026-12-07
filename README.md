# eac-ubuntu-nvidia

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
- **Guided Mode (`--guided`, default):** Always prefers **Ubuntu/Canonical pre-signed modules** and removes conflicting unsigned DKMS modules. **Advantage:** zero blue BIOS screens on reboot. If your kernel has no pre-signed package, Guided Mode warns you instead of auto-triggering MOK.
- **Experimental Mode (`--experimental`):** Lets you opt into **MOK key enrollment** (`MOK.der` copied to `/boot/efi/MOK.der`) if you run custom/newer kernels without pre-signed packages. **Advantage:** once enrolled in UEFI, future DKMS builds work automatically with Secure Boot — **Warning:** requires navigating the blue `MOK Management` screen on reboot:
  - Choose **Enroll MOK** → **Continue** → **Yes** → enter the temporary password you created → **Reboot**.
  - If your firmware only shows **Enroll key from disk** vs **Enroll hash from disk**: pick **Enroll key from disk** → **EFI** → **`MOK.der`** (never `hash`).

---

## License

MIT License — see [LICENSE](LICENSE).
