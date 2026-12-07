# eac-ubuntu-nvidia

![eac-ubuntu-nvidia banner](assets/banner.svg)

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
- **Modo Guiado (`--guided`, por defecto):** Siempre usa **módulos pre-firmados por Ubuntu/Canonical** y retira módulos DKMS sin firma que estorben. **Ventaja:** cero pantallas azules en el arranque. Además deja intactos tu menú/espera de GRUB y la persistencia del journal. Si tu kernel no tiene paquete pre-firmado, te avisa sin activar MOK a la fuerza.
- **Modo Experimental (`--experimental`):** Te deja activar **llave MOK** (`MOK.der` en `/boot/efi/MOK.der`) si usas kernels custom sin paquete pre-firmado, así como ajustes opcionales de menú GRUB visible (3s) y logs persistentes (`/var/log/journal`). **Ventaja:** una vez registrada la llave en UEFI, futuras compilaciones DKMS funcionan con Secure Boot — **Advertencia:** exige navegar la pantalla azul `MOK Management` al reiniciar:
  - Elige **Enroll MOK** → **Continue** → **Yes** → escribe la contraseña temporal que creaste → **Reboot**.
  - Si tu BIOS solo muestra **Enroll key from disk** vs **Enroll hash from disk**: elige **Enroll key from disk** → **EFI** → **`MOK.der`** (nunca `hash`).

---

## Actualizaciones de Kernel y Daños Colaterales

Los módulos pre-firmados por Canonical (`linux-modules-nvidia-<rama>-<kver>`) están firmados **para cada versión específica de kernel oficial**, no con una firma universal para cualquier kernel. Si una actualización instala un kernel más nuevo antes de que exista su paquete `linux-modules-nvidia-*` (o si instalas un kernel custom/mainline), Secure Boot bloqueará el módulo NVIDIA sin firma (`Key was rejected by service`) y ese kernel puede arrancar sin gráfica dedicada o sin pantalla.

### 1. Cómo comprobar qué kernels tienen módulo NVIDIA firmado
```bash
uname -r                                  # Kernel que estás usando ahora
ls /boot/vmlinuz-*                        # Todos los kernels instalados
dpkg -l | grep linux-modules-nvidia       # Paquetes de módulos NVIDIA firmados
```

### 2. Daños colaterales al actualizar o desinstalar un kernel
- **Nunca desinstales el kernel en uso (`uname -r`)** ni el **último kernel que sí funciona**: tu PC puede quedar sin poder arrancar.
- **No borres archivos de `/boot` a mano** (`rm /boot/...`): usa siempre `apt` para no dejar entradas rotas en GRUB o `initramfs`.
- **Cuidado con `apt autoremove`:** si arrancaste en un kernel nuevo donde falló NVIDIA, `autoremove` podría intentar borrar tu kernel anterior que sí funcionaba si no arrancas primero en él.
- **Vigila el espacio libre en `/boot`:** acumular kernels viejos puede llenar `/boot` y provocar que una actualización de `initramfs` o de drivers quede a medias.

### 3. Forma segura de recuperar y quitar un kernel problemático
1. Reinicia y elige tu **kernel anterior que sí funciona** en GRUB (**Opciones avanzadas para Ubuntu/Zorin**).
2. Comprueba que `nvidia-smi` responde bien en ese kernel de respaldo.
3. Solo después de confirmar que ese kernel arranca sin fallos, purga el kernel problemático y actualiza GRUB:
   ```bash
   sudo apt purge linux-image-<version-problematica> linux-headers-<version-problematica>
   sudo update-grub
   ```

---

## Licencia

Licencia MIT — consulta [LICENSE](LICENSE).
