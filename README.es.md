# eac-ubuntu-nvidia

> [English](README.md) | **Español**

Asistente guiado y bilingüe (**Español / English**) para configurar **Easy Anti-Cheat Linux v2 (Fortnite)** en **Ubuntu, Zorin OS, Linux Mint, Pop!_OS y Debian** con tarjetas **NVIDIA** y **UEFI Secure Boot**.

---

## Por qué existe este proyecto

Mientras que en Arch/CachyOS existen kernels firmados específicos (`linux-cachyos-eac`), en Ubuntu, Zorin OS o Mint con tarjeta NVIDIA suelen aparecer tres problemas al intentar jugar Fortnite:

1. **Faltan los parámetros de arranque de EAC v2** (`lockdown=integrity`, `iommu.passthrough=0`, `kexec` desactivado, BPF LSM).
2. **Secure Boot rechaza el driver NVIDIA** (`modprobe: ERROR: could not insert 'nvidia': Key was rejected by service`) cuando DKMS compila un módulo local sin firma que eclipsa al paquete firmado por Canonical.
3. **Menú GRUB oculto (`GRUB_TIMEOUT=0`) y logs volátiles**, que te dejan a ciegas si un kernel se traba al encender.

Este script diagnostica tu equipo automáticamente, te explica qué va a hacer en lenguaje claro, respalda tu configuración de arranque y empareja EAC v2 con **drivers NVIDIA firmados**.

---

## Sistemas compatibles

- **Distribuciones:** Ubuntu 24.04+, Zorin OS 18+, Linux Mint 22+, Pop!_OS, Debian (con GRUB y `apt`)
- **Gráficas:** NVIDIA (y laptops híbridas AMD/Intel + NVIDIA)
- **Requisitos de BIOS:** **UEFI Secure Boot activado** y **TPM 2.0** activo

---

## Uso rápido

```bash
git clone https://github.com/Acourd/eac-ubuntu-nvidia.git
cd eac-ubuntu-nvidia
chmod +x setup-eac-nvidia.sh
sudo ./setup-eac-nvidia.sh
```

### Modo simulación (sin modificar nada)
Revisa qué detecta en tu PC y qué comandos aplicaría antes de tocar el sistema:

```bash
./setup-eac-nvidia.sh --dry-run
```

### Deshacer cambios de GRUB
```bash
sudo ./setup-eac-nvidia.sh --uninstall
```

---

## Qué driver NVIDIA conviene elegir

| Rama | Estado con EAC + Secure Boot | Notas |
| :--- | :--- | :--- |
| **`580` (Recomendado)** | **Estable** | Rama de producción con paquetes oficiales pre-firmados por Canonical (`linux-modules-nvidia-580-*`) en múltiples kernels. |
| **`595`** | Precaución | En algunos equipos híbridos con `iommu.passthrough=0` + `lockdown` puede dar fallos de memoria DRM (`NvKmsKapiMemory`) o no tener paquete firmado en kernels previos. |
| **`570` / `550`** | Respaldo | Útiles si tu repositorio no incluye la rama `580`. |

---

## Comprobación después de reiniciar

```bash
nvidia-smi                                  # Debe mostrar tu tarjeta NVIDIA
mokutil --sb-state                          # Debe mostrar: SecureBoot enabled
cat /sys/kernel/security/lockdown           # Debe mostrar: [integrity]
cat /proc/sys/kernel/kexec_load_disabled    # Debe devolver: 1
```

### Opción Práctica (Sin MOK) vs. Avanzada (MOK) — Nota importante
- **Modo Guiado (`--guided`, por defecto):** Siempre usa **módulos pre-firmados por Ubuntu/Canonical** y retira módulos DKMS sin firma que estorben. **Ventaja:** cero pantallas azules en el arranque. Si tu kernel no tiene paquete pre-firmado, te avisa sin activar MOK a la fuerza.
- **Modo Experimental (`--experimental`):** Te deja activar **llave MOK** (`MOK.der` en `/boot/efi/MOK.der`) si usas kernels custom sin paquete pre-firmado. **Ventaja:** una vez registrada la llave en UEFI, futuras compilaciones DKMS funcionan con Secure Boot — **Advertencia:** exige navegar la pantalla azul `MOK Management` al reiniciar:
  - Elige **Enroll MOK** → **Continue** → **Yes** → escribe la contraseña temporal que creaste → **Reboot**.
  - Si tu BIOS solo muestra **Enroll key from disk** vs **Enroll hash from disk**: elige **Enroll key from disk** → **EFI** → **`MOK.der`** (nunca `hash`).

---

## Licencia

Licencia MIT — consulta [LICENSE](LICENSE).
