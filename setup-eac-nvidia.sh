#!/usr/bin/env bash
# =============================================================================
# eac-ubuntu-nvidia — Guided & Experimental Setup for EAC Linux v2 (Fortnite)
# Supports: Ubuntu 24.04+, Zorin OS 18+, Linux Mint 22+, Pop!_OS / Debian
# Focus:    NVIDIA GPUs + UEFI Secure Boot + Kernel Lockdown Integrity
# =============================================================================

set -euo pipefail

VERSION="1.1.0"
ORIG_ARGS=("$@")
LANG_CODE=""
MODE=""          # guided | experimental
DRY_RUN=0
UNINSTALL=0
AUTO_YES=0
SELECTED_BRANCH=""

# Toggles (1 = enabled, 0 = skipped). Guided Mode keeps GRUB UX off by default.
DO_EAC_CFG=1
CUSTOM_EAC_LINE=""
DO_GRUB_UX=0
DO_NVIDIA=1
NVIDIA_SIGN_STRATEGY="canonical" # canonical | mok

EAC_CFG="/etc/default/grub.d/eac.cfg"
GRUB_FILE="/etc/default/grub"
GRUB_BACKUP="/etc/default/grub.eac-backup"
MOK_DER="/var/lib/shim-signed/mok/MOK.der"
EFI_MOK="/boot/efi/MOK.der"
DEFAULT_EAC_ARGS="lsm=landlock,lockdown,yama,integrity,apparmor,bpf lockdown=integrity iommu.passthrough=0 intel_iommu=on sysctl.kernel.kexec_load_disabled=1"

# Colors (safe fallback if not a TTY)
if [[ -t 1 ]]; then
  C_RESET='\033[0m'
  C_BOLD='\033[1m'
  C_DIM='\033[2m'
  C_BLUE='\033[1;34m'
  C_CYAN='\033[1;36m'
  C_GREEN='\033[1;32m'
  C_YELLOW='\033[1;33m'
  C_RED='\033[1;31m'
  C_MAGENTA='\033[1;35m'
else
  C_RESET='' C_BOLD='' C_DIM='' C_BLUE='' C_CYAN='' C_GREEN='' C_YELLOW='' C_RED='' C_MAGENTA=''
fi

usage() {
  cat <<'EOF'
Usage: sudo ./setup-eac-nvidia.sh [OPTIONS]

Options:
  --lang es|en       Set interface language (skip prompt)
  --guided           Run Guided Mode (recommended defaults)
  --experimental     Run Experimental / Custom Mode (step-by-step toggles)
  --driver <branch>  NVIDIA driver branch (e.g. 580, 595, 570, 550)
  --dry-run          Inspect system and show planned actions without modifying anything
  --uninstall        Remove EAC GRUB config and restore grub backup
  --yes              Skip interactive confirmation prompts
  -h, --help         Show this help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --lang)
      LANG_CODE="${2:-}"
      shift 2
      ;;
    --guided)
      MODE="guided"
      shift
      ;;
    --experimental|--custom)
      MODE="experimental"
      shift
      ;;
    --driver)
      SELECTED_BRANCH="${2:-}"
      shift 2
      ;;
    --dry-run)
      DRY_RUN=1
      shift
      ;;
    --uninstall)
      UNINSTALL=1
      shift
      ;;
    --yes)
      AUTO_YES=1
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1"
      usage
      exit 1
      ;;
  esac
done

msg() {
  local es_text="$1"
  local en_text="$2"
  if [[ "$LANG_CODE" == "en" ]]; then
    echo -e "$en_text"
  else
    echo -e "$es_text"
  fi
}

draw_header() {
  echo ""
  echo -e "${C_CYAN}┌──────────────────────────────────────────────────────────────┐${C_RESET}"
  echo -e "${C_CYAN}│${C_RESET}  ${C_BOLD}EAC Linux v2 (Fortnite) + NVIDIA Setup${C_RESET}            ${C_DIM}v${VERSION}${C_RESET}  ${C_CYAN}│${C_RESET}"
  echo -e "${C_CYAN}│${C_RESET}  ${C_DIM}Ubuntu • Zorin OS • Linux Mint • Pop!_OS • Debian${C_RESET}           ${C_CYAN}│${C_RESET}"
  echo -e "${C_CYAN}└──────────────────────────────────────────────────────────────┘${C_RESET}"
}

step_banner() {
  local progress="$1"
  local num="$2"
  local es_title="$3"
  local en_title="$4"
  echo ""
  echo -e "${C_BLUE}╭─[${C_CYAN}${progress}${C_BLUE}]────────────────────────────────────────────────────────╮${C_RESET}"
  if [[ "$LANG_CODE" == "en" ]]; then
    printf "${C_BLUE}│${C_RESET}  ${C_BOLD}STEP %s:${C_RESET} %-50s ${C_BLUE}│${C_RESET}\n" "$num" "$en_title"
  else
    printf "${C_BLUE}│${C_RESET}  ${C_BOLD}PASO %s:${C_RESET} %-50s ${C_BLUE}│${C_RESET}\n" "$num" "$es_title"
  fi
  echo -e "${C_BLUE}╰──────────────────────────────────────────────────────────────╯${C_RESET}"
}

badge_ok()   { echo -e "  ${C_GREEN}[ OK ]${C_RESET} $1"; }
badge_warn() { echo -e "  ${C_YELLOW}[WARN]${C_RESET} $1"; }
badge_err()  { echo -e "  ${C_RED}[FAIL]${C_RESET} $1"; }
badge_info() { echo -e "  ${C_CYAN}[INFO]${C_RESET} $1"; }

choose_language() {
  if [[ "$LANG_CODE" == "es" || "$LANG_CODE" == "en" ]]; then
    return
  fi
  draw_header
  echo ""
  echo -e "  ${C_BOLD}Select your language / Elige tu idioma:${C_RESET}"
  echo -e "    ${C_CYAN}1)${C_RESET} Español"
  echo -e "    ${C_CYAN}2)${C_RESET} English"
  echo ""
  read -rp "  Opción / Option [1/2] (default 1): " lang_choice || true
  case "${lang_choice:-1}" in
    2|en|EN|english|English) LANG_CODE="en" ;;
    *) LANG_CODE="es" ;;
  esac
}

choose_mode() {
  if [[ "$MODE" == "guided" || "$MODE" == "experimental" ]]; then
    return
  fi
  if [[ "$AUTO_YES" -eq 1 ]]; then
    MODE="guided"
    return
  fi
  echo ""
  msg "  ${C_BOLD}Elige el modo de configuración:${C_RESET}" \
      "  ${C_BOLD}Choose setup mode:${C_RESET}"
  msg "    ${C_GREEN}1) Modo Guiado (Recomendado)${C_RESET} — Aplica la configuración segura automática paso a paso." \
      "    ${C_GREEN}1) Guided Mode (Recommended)${C_RESET} — Applies the safe automatic setup step by step."
  msg "    ${C_MAGENTA}2) Modo Experimental / Flexible${C_RESET} — Decide cada paso (parámetros EAC, GRUB, rama NVIDIA y estrategia de firma)." \
      "    ${C_MAGENTA}2) Experimental / Custom Mode${C_RESET} — Choose every step individually (EAC flags, GRUB, NVIDIA branch & signing method)."
  echo ""
  read -rp "  Modo / Mode [1/2] (default 1): " mode_choice || true
  case "${mode_choice:-1}" in
    2|exp|experimental|custom) MODE="experimental" ;;
    *) MODE="guided" ;;
  esac
}

confirm_or_exit() {
  local es_q="$1"
  local en_q="$2"
  if [[ "$AUTO_YES" -eq 1 || "$DRY_RUN" -eq 1 ]]; then
    return 0
  fi
  local ans=""
  if [[ "$LANG_CODE" == "en" ]]; then
    read -rp "  $en_q [Y/n]: " ans || true
  else
    read -rp "  $es_q [S/n]: " ans || true
  fi
  case "${ans:-s}" in
    n|N|no|NO)
      msg "\n  ${C_YELLOW}Cancelado por el usuario. No se hicieron cambios.${C_RESET}" \
          "\n  ${C_YELLOW}Cancelled by user. No changes were made.${C_RESET}"
      read -rp "  Enter para cerrar / Press Enter to exit..." || true
      exit 0
      ;;
  esac
}

ask_yes_no() {
  local es_q="$1"
  local en_q="$2"
  local default_ans="${3:-y}"
  if [[ "$AUTO_YES" -eq 1 || "$DRY_RUN" -eq 1 ]]; then
    [[ "$default_ans" == "y" ]]
    return
  fi
  local ans=""
  if [[ "$LANG_CODE" == "en" ]]; then
    read -rp "  $en_q [Y/n]: " ans || true
  else
    read -rp "  $es_q [S/n]: " ans || true
  fi
  ans="${ans:-$default_ans}"
  [[ "$ans" =~ ^[sSyY] ]]
}

run_cmd() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo -e "  ${C_DIM}[dry-run] $*${C_RESET}"
  else
    "$@"
  fi
}

require_root_if_writing() {
  if [[ "$DRY_RUN" -eq 0 && "${EUID}" -ne 0 ]]; then
    echo ""
    msg "  ${C_YELLOW}Se necesitan permisos de administrador (sudo) para continuar.${C_RESET}" \
        "  ${C_YELLOW}Administrator privileges (sudo) are required to continue.${C_RESET}"
    if command -v sudo >/dev/null 2>&1; then
      local extra_args=("--lang" "$LANG_CODE")
      [[ -n "$MODE" ]] && extra_args+=("--${MODE}")
      exec sudo "$0" "${extra_args[@]}" "${ORIG_ARGS[@]}"
    else
      badge_err "$(msg 'Ejecuta este script como root.' 'Please run this script as root.')"
      read -rp "  Enter para cerrar / Press Enter to close..." || true
      exit 1
    fi
  fi
}

handle_uninstall() {
  require_root_if_writing
  step_banner "↺" "↺" "Revertir configuración de EAC Linux v2" "Revert EAC Linux v2 Configuration"
  if [[ -f "$EAC_CFG" ]]; then
    run_cmd rm -f "$EAC_CFG"
    badge_ok "$(msg "Eliminado: $EAC_CFG" "Removed: $EAC_CFG")"
  else
    badge_info "$(msg "No existía $EAC_CFG" "$EAC_CFG was not present")"
  fi
  if [[ -f "$GRUB_BACKUP" ]]; then
    run_cmd cp "$GRUB_BACKUP" "$GRUB_FILE"
    badge_ok "$(msg "Restaurado respaldo: $GRUB_FILE" "Restored backup: $GRUB_FILE")"
  fi
  run_cmd update-grub
  echo ""
  badge_ok "$(msg 'Listo. Reinicia para volver al arranque normal.' 'Done. Reboot to return to normal boot parameters.')"
  if [[ "$AUTO_YES" -eq 0 && "$DRY_RUN" -eq 0 ]]; then
    read -rp "  Presiona Enter para salir / Press Enter to exit..." || true
  fi
  exit 0
}

detect_system() {
  KVER="$(uname -r)"
  DISTRO_NAME="$(. /etc/os-release 2>/dev/null && echo "${PRETTY_NAME:-Linux}" || echo "Linux")"
  CPU_VENDOR="$(grep -m1 -oE 'AuthenticAMD|GenuineIntel' /proc/cpuinfo 2>/dev/null || echo "Unknown")"
  HAS_NVIDIA_PCI="$(lspci 2>/dev/null | grep -iE 'vga|3d|display' | grep -i nvidia || true)"

  if command -v mokutil >/dev/null 2>&1; then
    SB_STATE="$(mokutil --sb-state 2>/dev/null || echo "unknown")"
  else
    SB_STATE="mokutil_missing"
  fi

  if [[ -e /dev/tpmrm0 || -d /sys/class/tpm/tpm0 ]]; then
    TPM_STATE="present"
  else
    TPM_STATE="missing"
  fi

  CURRENT_DRV_PKG="$(dpkg-query -W -f='${Package} (${Version})\n' 'nvidia-driver-*' 2>/dev/null | grep -v 'binary' | head -n1 || true)"
  CURRENT_BRANCH="$(echo "$CURRENT_DRV_PKG" | sed -nE 's/^nvidia-driver-([0-9]+).*/\1/p')"
  ACTIVE_SMI="$(nvidia-smi --query-gpu=driver_version --format=csv,noheader 2>/dev/null | head -n1 || true)"
  DKMS_LIST="$(dkms status nvidia 2>/dev/null || true)"
}

choose_driver_branch() {
  if [[ -n "$SELECTED_BRANCH" ]]; then
    return
  fi

  local rec_branch="580"
  echo ""
  msg "  ${C_BOLD}Guía rápida de drivers NVIDIA para EAC + Secure Boot:${C_RESET}" \
      "  ${C_BOLD}Quick NVIDIA driver guide for EAC + Secure Boot:${C_RESET}"
  msg "    • ${C_GREEN}580 (Recomendado):${C_RESET} Rama estable con módulos firmados por Ubuntu/Canonical." \
      "    • ${C_GREEN}580 (Recommended):${C_RESET} Stable branch with Ubuntu/Canonical pre-signed modules."
  msg "    • ${C_YELLOW}595:${C_RESET} En algunos equipos con iommu.passthrough=0 + lockdown puede fallar al asignar memoria DRM o carecer de módulos firmados en ciertos kernels." \
      "    • ${C_YELLOW}595:${C_RESET} On some laptops with iommu.passthrough=0 + lockdown it may fail DRM memory allocation or lack signed modules for older kernels."
  msg "    • ${C_DIM}570 / 550:${C_RESET} Respaldo si tu repo no ofrece 580." \
      "    • ${C_DIM}570 / 550:${C_RESET} Fallback if your repo does not offer 580."

  echo ""
  msg "  ${C_BOLD}Estrategia de firma para Secure Boot (Sin MOK vs. MOK):${C_RESET}" \
      "  ${C_BOLD}Secure Boot Signing Strategy (No-MOK vs. MOK):${C_RESET}"
  msg "    • ${C_GREEN}Práctica — Sin MOK (Por defecto en Modo Guiado):${C_RESET} usa el módulo oficial firmado por Canonical y retira DKMS local. Cero pantallas azules al reiniciar." \
      "    • ${C_GREEN}Practical — No MOK (Default in Guided Mode):${C_RESET} uses Ubuntu/Canonical's pre-signed module and removes local DKMS. Zero blue BIOS screens on reboot."
  msg "    • ${C_YELLOW}Avanzada — Llave MOK (Solo Modo Experimental):${C_RESET} útil si usas un kernel custom sin paquete firmado (sirve para futuras actualizaciones), pero exige navegar la pantalla azul MOK Management al reiniciar." \
      "    • ${C_YELLOW}Advanced — MOK Key (Experimental Mode only):${C_RESET} useful for custom kernels without pre-signed packages (persists across updates), but requires navigating the blue MOK Management screen at reboot."

  if [[ "$AUTO_YES" -eq 1 || "$DRY_RUN" -eq 1 ]]; then
    SELECTED_BRANCH="$rec_branch"
    return
  fi

  echo ""
  if [[ -n "$CURRENT_BRANCH" ]]; then
    msg "  Tu rama actual detectada es: ${C_CYAN}${CURRENT_BRANCH}${C_RESET}" \
        "  Your detected current branch is: ${C_CYAN}${CURRENT_BRANCH}${C_RESET}"
  fi
  if [[ "$LANG_CODE" == "en" ]]; then
    read -rp "  Which NVIDIA branch do you want to use? [580/595/570/550] (default 580): " br || true
  else
    read -rp "  ¿Qué rama NVIDIA quieres usar? [580/595/570/550] (por defecto 580): " br || true
  fi
  SELECTED_BRANCH="${br:-$rec_branch}"
}

configure_experimental_options() {
  echo ""
  msg "  ${C_MAGENTA}${C_BOLD}Configuración flexible (Modo Experimental):${C_RESET}" \
      "  ${C_MAGENTA}${C_BOLD}Flexible Configuration (Experimental Mode):${C_RESET}"

  if ask_yes_no "1) ¿Configurar parámetros EAC Linux v2 en ${EAC_CFG}?" "1) Configure EAC Linux v2 boot flags in ${EAC_CFG}?" "y"; then
    DO_EAC_CFG=1
    if [[ "$AUTO_YES" -eq 0 && "$DRY_RUN" -eq 0 ]]; then
      echo -e "     ${C_DIM}Default: ${DEFAULT_EAC_ARGS}${C_RESET}"
      if ask_yes_no "   ¿Quieres editar manualmente los flags del kernel?" "   Do you want to manually edit the kernel flags?" "n"; then
        read -rp "   Flags: " CUSTOM_EAC_LINE || true
      fi
    fi
  else
    DO_EAC_CFG=0
  fi

  if ask_yes_no "2) [Diagnóstico opcional] ¿Activar menú GRUB visible (3s) y logs persistentes (/var/log/journal)?" "2) [Optional diagnostics] Enable 3s visible GRUB menu and persistent logs (/var/log/journal)?" "n"; then
    DO_GRUB_UX=1
  else
    DO_GRUB_UX=0
  fi

  if ask_yes_no "3) ¿Instalar / ajustar el driver NVIDIA?" "3) Install / configure the NVIDIA driver?" "y"; then
    DO_NVIDIA=1
    choose_driver_branch
    if [[ "$AUTO_YES" -eq 0 && "$DRY_RUN" -eq 0 ]]; then
      echo ""
      msg "   ${C_YELLOW}⚠ Advertencia sobre MOK:${C_RESET} la opción MOK requiere interactuar con la pantalla azul del BIOS al reiniciar." \
          "   ${C_YELLOW}⚠ MOK Warning:${C_RESET} the MOK option requires navigating a blue BIOS/UEFI screen on reboot."
      msg "   Elige estrategia de firma para Secure Boot:" "   Choose Secure Boot signing strategy:"
      msg "     a) Práctica (Sin MOK — Recomendada): módulo pre-firmado Canonical + limpiar DKMS" \
          "     a) Practical (No MOK — Recommended): Canonical pre-signed module + clean DKMS"
      msg "     b) Avanzada (MOK): forzar DKMS + copiar/importar llave MOK (/boot/efi/MOK.der)" \
          "     b) Advanced (MOK): force DKMS + copy/import MOK key (/boot/efi/MOK.der)"
      read -rp "   Opción / Option [a/b] (default a): " strat || true
      case "${strat:-a}" in
        b|B|mok) NVIDIA_SIGN_STRATEGY="mok" ;;
        *) NVIDIA_SIGN_STRATEGY="canonical" ;;
      esac
    fi
  else
    DO_NVIDIA=0
  fi
}

main() {
  choose_language
  if [[ "$UNINSTALL" -eq 1 ]]; then
    handle_uninstall
  fi

  choose_mode
  require_root_if_writing

  draw_header
  if [[ "$DRY_RUN" -eq 1 ]]; then
    echo ""
    badge_warn "$(msg 'MODO SIMULACIÓN (DRY-RUN) — No se modificará ningún archivo' 'DRY-RUN MODE — No files will be modified')"
  fi
  if [[ "$MODE" == "experimental" ]]; then
    badge_info "$(msg 'Modo activo: Experimental / Flexible' 'Active mode: Experimental / Custom')"
  else
    badge_info "$(msg 'Modo activo: Guiado (Recomendado)' 'Active mode: Guided (Recommended)')"
  fi

  # ---------------------------------------------------------------------------
  # STEP 1: System Diagnosis
  # ---------------------------------------------------------------------------
  step_banner "■□□□" "1/4" "Diagnóstico de tu equipo" "System Diagnosis"
  detect_system

  badge_info "$(msg "Sistema:    ${C_BOLD}${DISTRO_NAME}${C_RESET}" "OS:         ${C_BOLD}${DISTRO_NAME}${C_RESET}")"
  badge_info "$(msg "Kernel:     ${C_BOLD}${KVER}${C_RESET}" "Kernel:     ${C_BOLD}${KVER}${C_RESET}")"
  badge_info "$(msg "CPU:        ${CPU_VENDOR}" "CPU:        ${CPU_VENDOR}")"

  if [[ -n "$HAS_NVIDIA_PCI" ]]; then
    badge_ok "GPU NVIDIA: ${HAS_NVIDIA_PCI}"
  else
    badge_err "$(msg 'GPU NVIDIA: No detectada en lspci' 'NVIDIA GPU: Not detected in lspci')"
  fi

  if echo "$SB_STATE" | grep -qi "enabled"; then
    badge_ok "Secure Boot: ON ($SB_STATE)"
  else
    badge_warn "$(msg "Secure Boot: OFF / No verificado ($SB_STATE) — EAC v2 exige activarlo en BIOS" \
                      "Secure Boot: OFF / Unverified ($SB_STATE) — EAC v2 requires enabling it in BIOS")"
  fi

  if [[ "$TPM_STATE" == "present" ]]; then
    badge_ok "TPM 2.0: $(msg 'Detectado' 'Detected')"
  else
    badge_warn "TPM 2.0: $(msg 'No detectado (/dev/tpmrm0)' 'Not detected (/dev/tpmrm0)')"
  fi

  if [[ -n "$CURRENT_DRV_PKG" ]]; then
    badge_info "Driver pkg: ${CURRENT_DRV_PKG}"
  else
    badge_warn "$(msg 'Driver pkg: Ninguno detectado' 'Driver pkg: None detected')"
  fi

  if [[ -n "$ACTIVE_SMI" ]]; then
    badge_ok "$(msg "Driver vivo: ${ACTIVE_SMI} (cargado)" "Live driver: ${ACTIVE_SMI} (loaded)")"
  else
    badge_warn "$(msg "Driver vivo: No cargado en ${KVER}" "Live driver: Not loaded on ${KVER}")"
  fi

  if [[ "$CURRENT_BRANCH" == "595" ]]; then
    echo ""
    badge_warn "$(msg 'Tienes la rama 595. Se recomienda cambiar a 580 para evitar fallos DRM o de firma.' \
                      'Branch 595 detected. Switching to 580 is recommended to avoid DRM or signing issues.')"
  fi

  # Check other installed kernels for missing signed NVIDIA packages
  local other_kernels
  other_kernels="$(ls /boot/vmlinuz-* 2>/dev/null | sed 's|/boot/vmlinuz-||' | sort -u || true)"
  if [[ -n "$other_kernels" ]]; then
    local missing_k=""
    while IFS= read -r kv; do
      [[ -z "$kv" ]] && continue
      if ! dpkg-query -W -f='${db:Status-Abbrev}\n' "linux-modules-nvidia-*-${kv}" 2>/dev/null | grep -q '^ii'; then
        missing_k+="${kv} "
      fi
    done <<< "$other_kernels"
    if [[ -n "$missing_k" ]]; then
      badge_warn "$(msg "Kernels instalados sin módulo NVIDIA pre-firmado: ${missing_k}" \
                        "Installed kernels without a pre-signed NVIDIA module: ${missing_k}")"
      msg "    ${C_DIM}Si actualizas a un kernel sin módulo firmado, NVIDIA puede fallar con Secure Boot.${C_RESET}" \
          "    ${C_DIM}If you boot into a kernel without a signed module, NVIDIA may fail under Secure Boot.${C_RESET}"
    fi
  fi

  if [[ "$MODE" == "experimental" ]]; then
    configure_experimental_options
  else
    DO_GRUB_UX=0
    choose_driver_branch
    echo ""
    msg "  ${C_BOLD}Resumen de lo que hará el Modo Guiado (mínimo y limpio):${C_RESET}" \
        "  ${C_BOLD}Summary of Guided Mode actions (minimal & clean):${C_RESET}"
    msg "    1. Configurar EAC Linux v2 en ${EAC_CFG} (con respaldo de ${GRUB_FILE})." \
        "    1. Configure EAC Linux v2 in ${EAC_CFG} (backing up ${GRUB_FILE})."
    msg "    2. Instalar NVIDIA ${SELECTED_BRANCH} con módulos pre-firmados por Canonical (sin MOK)." \
        "    2. Install NVIDIA ${SELECTED_BRANCH} with Canonical pre-signed modules (no MOK)."
    msg "    ${C_DIM}Nota: Tu menú GRUB y logs no se modifican en Modo Guiado (disponible en --experimental).${C_RESET}" \
        "    ${C_DIM}Note: Your GRUB menu and logs are untouched in Guided Mode (available in --experimental).${C_RESET}"
    echo ""
    confirm_or_exit "¿Deseas continuar y aplicar estos cambios?" "Do you want to continue and apply these changes?"
  fi

  # ---------------------------------------------------------------------------
  # STEP 2: GRUB & Boot Safety
  # ---------------------------------------------------------------------------
  step_banner "■■□□" "2/4" "Configurando GRUB y respaldo seguro" "Configuring GRUB and Safe Fallback"

  if [[ "$DO_EAC_CFG" -eq 1 || "$DO_GRUB_UX" -eq 1 ]]; then
    if [[ -f "$GRUB_FILE" && ! -f "$GRUB_BACKUP" ]]; then
      run_cmd cp "$GRUB_FILE" "$GRUB_BACKUP"
      badge_ok "$(msg "Respaldo guardado: $GRUB_BACKUP" "Backup saved: $GRUB_BACKUP")"
    fi
  fi

  if [[ "$DO_EAC_CFG" -eq 1 ]]; then
    local eac_args="${CUSTOM_EAC_LINE:-$DEFAULT_EAC_ARGS}"
    run_cmd mkdir -p /etc/default/grub.d
    if [[ "$DRY_RUN" -eq 1 ]]; then
      echo -e "  ${C_DIM}[dry-run] write $EAC_CFG ($eac_args)${C_RESET}"
    else
      cat <<EOF > "$EAC_CFG"
# EAC Linux v2 (Fortnite) boot integrity flags
GRUB_CMDLINE_LINUX_DEFAULT="\$GRUB_CMDLINE_LINUX_DEFAULT ${eac_args}"
EOF
    fi
    badge_ok "$(msg "Escrito: $EAC_CFG" "Written: $EAC_CFG")"
  else
    badge_info "$(msg 'Paso omitido: eac.cfg' 'Skipped: eac.cfg')"
  fi

  if [[ "$DO_GRUB_UX" -eq 1 ]]; then
    run_cmd mkdir -p /var/log/journal
    if [[ -f "$GRUB_FILE" ]]; then
      run_cmd sed -i 's/GRUB_TIMEOUT_STYLE=hidden/GRUB_TIMEOUT_STYLE=menu/; s/GRUB_TIMEOUT=0/GRUB_TIMEOUT=3/' "$GRUB_FILE"
    fi
    badge_ok "$(msg 'GRUB visible 3s + /var/log/journal activados.' '3s visible GRUB + /var/log/journal enabled.')"
  else
    badge_info "$(msg 'Paso omitido: menú GRUB y journal' 'Skipped: GRUB menu & journal')"
  fi

  if [[ "$DO_EAC_CFG" -eq 1 || "$DO_GRUB_UX" -eq 1 ]]; then
    run_cmd update-grub
    badge_ok "$(msg 'GRUB regenerado.' 'GRUB regenerated.')"
  fi

  # ---------------------------------------------------------------------------
  # STEP 3: Signed NVIDIA Driver & DKMS Conflict Resolution
  # ---------------------------------------------------------------------------
  step_banner "■■■□" "3/4" "Configurando driver NVIDIA" "Configuring NVIDIA Driver"

  if [[ "$DO_NVIDIA" -eq 0 ]]; then
    badge_info "$(msg 'Paso omitido por el usuario: driver NVIDIA' 'Skipped by user: NVIDIA driver')"
  else
    run_cmd apt-get update
    run_cmd apt-get install -y mokutil "nvidia-driver-${SELECTED_BRANCH}"

    local signed_pkg="linux-modules-nvidia-${SELECTED_BRANCH}-${KVER}"
    if [[ "$NVIDIA_SIGN_STRATEGY" == "canonical" ]] && apt-cache show "$signed_pkg" >/dev/null 2>&1; then
      badge_ok "$(msg "Paquete pre-firmado disponible: $signed_pkg" "Pre-signed package available: $signed_pkg")"
      run_cmd apt-get install -y "$signed_pkg"

      if [[ -n "$DKMS_LIST" ]]; then
        local dkms_ver
        dkms_ver="$(echo "$DKMS_LIST" | head -n1 | sed -nE 's/^nvidia\/([^,]+),.*/\1/p')"
        if [[ -n "$dkms_ver" ]]; then
          badge_info "$(msg "Retirando copia DKMS sin firma ($dkms_ver)..." "Removing unsigned DKMS copy ($dkms_ver)...")"
          run_cmd dkms remove -m nvidia -v "$dkms_ver" -k "$KVER" || true
          run_cmd depmod -a "$KVER" || true
        fi
      fi
    else
      if [[ "$MODE" == "guided" ]]; then
        badge_warn "$(msg "No existe paquete pre-firmado exacto para ${KVER}." "No exact pre-signed package exists for ${KVER}.")"
        msg "    • En Modo Guiado NO se activa MOK automáticamente para evitar bloqueos en pantalla azul." \
            "    • Guided Mode does NOT auto-trigger MOK to avoid confusing blue BIOS screens."
        msg "    • Opciones: (1) usar un kernel estándar Ubuntu con paquete firmado, o (2) ejecutar --experimental y elegir MOK." \
            "    • Options: (1) use a standard Ubuntu kernel with a signed package, or (2) run --experimental and pick MOK."
      else
        badge_warn "$(msg "Usando flujo DKMS + llave MOK para ${KVER}." "Using DKMS + MOK key flow for ${KVER}.")"
        if [[ -f "$MOK_DER" && -d /boot/efi ]]; then
          run_cmd cp "$MOK_DER" "$EFI_MOK"
          badge_ok "$(msg "Llave copiada a ${EFI_MOK}" "Key copied to ${EFI_MOK}")"
          if [[ "$DRY_RUN" -eq 0 ]]; then
            mokutil --import "$MOK_DER" || true
          else
            echo -e "  ${C_DIM}[dry-run] mokutil --import $MOK_DER${C_RESET}"
          fi
        fi
      fi
    fi
  fi

  # ---------------------------------------------------------------------------
  # STEP 4: Final Instructions
  # ---------------------------------------------------------------------------
  step_banner "■■■■" "4/4" "Pasos finales y verificación" "Final Steps & Verification"

  msg "  1. ${C_BOLD}Reinicia tu computadora.${C_RESET}" \
      "  1. ${C_BOLD}Reboot your computer.${C_RESET}"
  msg "  2. Si aparece la pantalla azul ${C_CYAN}MOK Management${C_RESET}:" \
      "  2. If the blue ${C_CYAN}MOK Management${C_RESET} screen appears:"
  msg "       • Elige ${C_GREEN}Enroll MOK${C_RESET} -> Continue -> Yes -> tu contraseña -> Reboot." \
      "       • Choose ${C_GREEN}Enroll MOK${C_RESET} -> Continue -> Yes -> your password -> Reboot."
  msg "       • Si solo ves 'Enroll key from disk' vs 'hash': elige ${C_GREEN}Enroll key from disk -> EFI -> MOK.der${C_RESET} (nunca hash)." \
      "       • If you only see 'Enroll key from disk' vs 'hash': choose ${C_GREEN}Enroll key from disk -> EFI -> MOK.der${C_RESET} (never hash)."
  msg "  3. Al volver al escritorio, comprueba todo con:" \
      "  3. Once back on your desktop, verify with:"
  echo -e "       ${C_CYAN}nvidia-smi${C_RESET}"
  echo -e "       ${C_CYAN}cat /sys/kernel/security/lockdown${C_RESET}         ${C_DIM}# [integrity]${C_RESET}"
  echo -e "       ${C_CYAN}cat /proc/sys/kernel/kexec_load_disabled${C_RESET}  ${C_DIM}# 1${C_RESET}"
  echo ""
  msg "  ${C_DIM}Para revertir GRUB en cualquier momento: sudo $0 --uninstall${C_RESET}" \
      "  ${C_DIM}To revert GRUB changes at any time: sudo $0 --uninstall${C_RESET}"
  echo ""

  if [[ "$AUTO_YES" -eq 0 && "$DRY_RUN" -eq 0 ]]; then
    read -rp "  Presiona Enter para salir / Press Enter to exit..." || true
  fi
}

main
