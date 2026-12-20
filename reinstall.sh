#!/usr/bin/env bash
# ==============================================================================
#  VPS CLEAN REINSTALLER v5 (Ubuntu 26.04/24.04/22.04 & Debian 13/12/11)
#  Menú personalizado sobre motor probado de reinstalación (bin456789/reinstall)
# ------------------------------------------------------------------------------
#  Repositorio GitHub : https://github.com/golbert19/formateo-vps
#  Grupo de Telegram  : https://t.me/vpsgratis2026
#  Donaciones PayPal  : golbert92serviciosgenerales@gmail.com
# ==============================================================================

set -euo pipefail

# === CONFIGURACIÓN PERSONALIZABLE ===
GITHUB_REPO="https://github.com/golbert19/formateo-vps"

# Contraseña root por defecto si presionas Enter sin escribir una nueva
DEFAULT_ROOT_PASS="VpsGratis2026!"

# Créditos
PAYPAL_EMAIL="golbert92serviciosgenerales@gmail.com"
TELEGRAM_GROUP="https://t.me/vpsgratis2026"

# Motor open-source probado en producción (MIT)
ENGINE_URL_PRIMARY="https://raw.githubusercontent.com/bin456789/reinstall/main/reinstall.sh"
ENGINE_URL_MIRROR="https://cdn.jsdelivr.net/gh/bin456789/reinstall@main/reinstall.sh"
ENGINE_FILE="/tmp/vps-reinstall-engine.sh"

# === COLORES ===
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BLUE='\033[0;34m'
BOLD='\033[1m'
NC='\033[0m'

# === VALIDACIONES INICIALES ===
if [[ $EUID -ne 0 ]]; then
  echo -e "${RED}[ERROR] Debes ejecutar este script como root (usa: sudo -i).${NC}"
  exit 1
fi

# Verificar virtualización (no compatible con OpenVZ / LXC)
if command -v systemd-detect-virt >/dev/null 2>&1; then
  VIRT=$(systemd-detect-virt || true)
  case "$VIRT" in
    openvz|lxc|lxc-libvirt|docker|podman)
      echo -e "${RED}[ERROR] Virtualización '$VIRT' detectada.${NC}"
      echo "Este script requiere virtualización completa (KVM, VMware, Xen HVM, Hyper-V)."
      exit 1
      ;;
  esac
fi

# Asegurar curl o wget
if ! command -v curl >/dev/null 2>&1 && ! command -v wget >/dev/null 2>&1; then
  echo -e "${YELLOW}Instalando curl...${NC}"
  if command -v apt-get >/dev/null 2>&1; then
    apt-get update -qq && apt-get install -y -qq curl
  elif command -v dnf >/dev/null 2>&1; then
    dnf install -y -q curl
  elif command -v yum >/dev/null 2>&1; then
    yum install -y -q curl
  fi
fi

download_file() {
  local url="$1"
  local dest="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$url" -o "$dest"
  else
    wget -qO "$dest" "$url"
  fi
}

ARCH=$(uname -m)

# === BANNER Y MENÚ ===
clear
echo -e "${CYAN}${BOLD}"
echo "================================================================"
echo "         REINSTALADOR LIMPIO DE VPS v5 (MOTOR PROBADO)          "
echo "================================================================"
echo -e "${NC}${GREEN}  Telegram Grupo    :${NC} ${TELEGRAM_GROUP}"
echo -e "${YELLOW}  Donaciones PayPal :${NC} ${PAYPAL_EMAIL}"
echo -e "${BLUE}  GitHub            :${NC} ${GITHUB_REPO}"
echo -e "${CYAN}================================================================${NC}"
echo -e "  Arquitectura detectada: ${BOLD}${ARCH}${NC}"
echo ""
echo -e "${BOLD}  Selecciona el sistema operativo limpio a instalar:${NC}"
echo ""
echo -e "   ${GREEN}1)${NC} Ubuntu 26.04 LTS (Resolute Raccoon) ${YELLOW}[Más reciente]${NC}"
echo -e "   ${GREEN}2)${NC} Ubuntu 24.04 LTS (Noble Numbat)"
echo -e "   ${GREEN}3)${NC} Ubuntu 22.04 LTS (Jammy Jellyfish)"
echo -e "   ${BLUE}4)${NC} Debian 13 (Trixie)                 ${YELLOW}[Más reciente]${NC}"
echo -e "   ${BLUE}5)${NC} Debian 12 (Bookworm)"
echo -e "   ${BLUE}6)${NC} Debian 11 (Bullseye)"
echo ""
echo -e "   ${RED}0)${NC} Salir"
echo -e "${CYAN}================================================================${NC}"
read -rp "Elige una opción [0-6]: " OS_CHOICE

case "$OS_CHOICE" in
  1) OS_NAME="ubuntu"; OS_VER="26.04"; OS_LABEL="Ubuntu 26.04 LTS (Resolute Raccoon)" ;;
  2) OS_NAME="ubuntu"; OS_VER="24.04"; OS_LABEL="Ubuntu 24.04 LTS (Noble Numbat)" ;;
  3) OS_NAME="ubuntu"; OS_VER="22.04"; OS_LABEL="Ubuntu 22.04 LTS (Jammy Jellyfish)" ;;
  4) OS_NAME="debian"; OS_VER="13";    OS_LABEL="Debian 13 (Trixie)" ;;
  5) OS_NAME="debian"; OS_VER="12";    OS_LABEL="Debian 12 (Bookworm)" ;;
  6) OS_NAME="debian"; OS_VER="11";    OS_LABEL="Debian 11 (Bullseye)" ;;
  0)
    echo "Operación cancelada."
    exit 0
    ;;
  *)
    echo -e "${RED}[ERROR] Opción inválida.${NC}"
    exit 1
    ;;
esac

# === CONTRASEÑA ROOT ===
echo ""
echo -e "${YELLOW}Configuración de nueva contraseña ROOT:${NC}"
echo -e "  (Deja en blanco y presiona Enter para usar: ${BOLD}${DEFAULT_ROOT_PASS}${NC})"
read -rsp "Nueva contraseña root: " USER_PASS
echo ""
if [[ -n "$USER_PASS" ]]; then
  read -rsp "Confirma la nueva contraseña root: " USER_PASS_CONFIRM
  echo ""
  if [[ "$USER_PASS" != "$USER_PASS_CONFIRM" ]]; then
    echo -e "${RED}[ERROR] Las contraseñas no coinciden.${NC}"
    exit 1
  fi
  NEW_ROOT_PASS="$USER_PASS"
else
  NEW_ROOT_PASS="$DEFAULT_ROOT_PASS"
fi

# === PUERTO SSH (OPCIONAL) ===
echo ""
read -rp "Puerto SSH [Enter para dejar 22]: " USER_SSH_PORT
SSH_PORT="${USER_SSH_PORT:-22}"
if ! [[ "$SSH_PORT" =~ ^[0-9]+$ ]] || (( SSH_PORT < 1 || SSH_PORT > 65535 )); then
  echo -e "${RED}[ERROR] Puerto SSH inválido: $SSH_PORT${NC}"
  exit 1
fi

# === RESUMEN Y CONFIRMACIÓN ===
echo ""
echo -e "${CYAN}================================================================${NC}"
echo -e "${BOLD}  RESUMEN DE FORMATEO${NC}"
echo -e "${CYAN}================================================================${NC}"
echo -e "  Sistema nuevo : ${GREEN}${OS_LABEL}${NC}"
echo -e "  Usuario SSH   : ${BOLD}root${NC}"
echo -e "  Puerto SSH    : ${BOLD}${SSH_PORT}${NC}"
echo -e "  Clave nueva   : ${YELLOW}(Configurada)${NC}"
echo -e "  Advertencia   : ${RED}${BOLD}SE BORRARÁN TODOS LOS DATOS DEL VPS${NC}"
echo -e "${CYAN}================================================================${NC}"
read -rp "Escribe 'SI' en mayúsculas para iniciar el formateo: " CONFIRM
if [[ "$CONFIRM" != "SI" ]]; then
  echo "Cancelado por el usuario."
  exit 0
fi

# === DESCARGAR MOTOR DE REINSTALACIÓN ===
echo ""
echo -e "${YELLOW}[1/2] Descargando motor de reinstalación...${NC}"
rm -f "$ENGINE_FILE"
if ! download_file "$ENGINE_URL_PRIMARY" "$ENGINE_FILE"; then
  echo -e "${YELLOW}Reintentando desde espejo CDN...${NC}"
  if ! download_file "$ENGINE_URL_MIRROR" "$ENGINE_FILE"; then
    echo -e "${RED}[ERROR] No se pudo descargar el motor de reinstalación.${NC}"
    echo "No se modificó nada en el VPS."
    exit 1
  fi
fi
chmod +x "$ENGINE_FILE"

# === EJECUTAR PREPARACIÓN SEGURA ===
echo -e "${YELLOW}[2/2] Preparando imagen oficial de ${OS_LABEL}, red y SSH...${NC}"
ENGINE_ARGS=("$OS_NAME" "$OS_VER" "--password" "$NEW_ROOT_PASS")
if [[ "$SSH_PORT" != "22" ]]; then
  ENGINE_ARGS+=("--ssh-port" "$SSH_PORT")
fi

# Si la preparación falla, el script se detiene SIN reiniciar ni dañar el VPS
if ! bash "$ENGINE_FILE" "${ENGINE_ARGS[@]}"; then
  echo ""
  echo -e "${RED}[ERROR] La preparación falló. El VPS NO será reiniciado.${NC}"
  echo -e "${YELLOW}Revisa el mensaje de arriba (si Ubuntu 26.04 aún no está habilitado en el espejo, prueba Ubuntu 24.04 o Debian 13).${NC}"
  rm -f "$ENGINE_FILE"
  exit 1
fi

rm -f "$ENGINE_FILE"

# === REINICIO FINAL ===
echo ""
echo -e "${GREEN}${BOLD}================================================================${NC}"
echo -e "${GREEN}${BOLD}  ¡PREPARACIÓN COMPLETADA CON ÉXITO!${NC}"
echo -e "${GREEN}${BOLD}================================================================${NC}"
echo -e "  El VPS se reiniciará en ${YELLOW}5 segundos${NC} para instalar ${BOLD}${OS_LABEL}${NC}."
echo -e "  Tiempo estimado de instalación limpia: ${BOLD}5 a 10 minutos${NC}."
echo -e "  Al terminar, conéctate por SSH:"
echo -e "    Usuario : ${BOLD}root${NC}"
echo -e "    Puerto  : ${BOLD}${SSH_PORT}${NC}"
echo -e "    Clave   : ${YELLOW}(La contraseña que configuraste)${NC}"
echo ""
echo -e "  Telegram : ${CYAN}${TELEGRAM_GROUP}${NC}"
echo -e "  PayPal   : ${YELLOW}${PAYPAL_EMAIL}${NC}"
echo -e "  GitHub   : ${BLUE}${GITHUB_REPO}${NC}"
echo -e "${GREEN}${BOLD}================================================================${NC}"
sleep 5
reboot
