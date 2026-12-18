#!/usr/bin/env bash
# ==============================================================================
#  VPS CLEAN REINSTALLER (Ubuntu 26.04 / 24.04 / 22.04 & Debian 13 / 12)
#  Formateo limpio desde RAM usando Alpine Linux + Cloud Images oficiales
# ------------------------------------------------------------------------------
#  Repositorio GitHub : https://github.com/golbert19/formateo-vps
#  Grupo de Telegram  : https://t.me/vpsgratis2026
#  Donaciones PayPal  : golbert92serviciosgenerales@gmail.com
# ==============================================================================

set -euo pipefail

# === CONFIGURACIÓN DEL REPOSITORIO ===
GITHUB_REPO="https://github.com/golbert19/formateo-vps"
GITHUB_RAW="https://raw.githubusercontent.com/golbert19/formateo-vps/main"

# Contraseña root por defecto si el usuario presiona Enter sin escribir una nueva
DEFAULT_ROOT_PASS="VpsGratis2026!"

# Créditos
PAYPAL_EMAIL="golbert92serviciosgenerales@gmail.com"
TELEGRAM_GROUP="https://t.me/vpsgratis2026"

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

# Detectar arquitectura
ARCH=$(uname -m)
case "$ARCH" in
  x86_64)  IMG_ARCH="amd64"; ALPINE_ARCH="x86_64" ;;
  aarch64) IMG_ARCH="arm64"; ALPINE_ARCH="aarch64" ;;
  *)
    echo -e "${RED}[ERROR] Arquitectura no soportada: $ARCH${NC}"
    exit 1
    ;;
esac

# Instalar dependencias mínimas si faltan
for cmd in curl cpio tar lsblk findmnt ip; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo -e "${YELLOW}Instalando dependencias necesarias...${NC}"
    if command -v apt-get >/dev/null 2>&1; then
      apt-get update -qq && apt-get install -y -qq curl cpio tar util-linux iproute2
      break
    elif command -v dnf >/dev/null 2>&1; then
      dnf install -y -q curl cpio tar util-linux iproute
      break
    elif command -v yum >/dev/null 2>&1; then
      yum install -y -q curl cpio tar util-linux iproute
      break
    fi
  fi
done

# Función para convertir prefijo CIDR (ej. 24) a máscara (ej. 255.255.255.0)
cidr_to_netmask() {
  local prefix="$1"
  local mask=""
  local full_octets=$((prefix / 8))
  local partial_bits=$((prefix % 8))
  for i in 0 1 2 3; do
    if (( i < full_octets )); then
      mask+="255"
    elif (( i == full_octets )); then
      mask+=$(( 256 - (1 << (8 - partial_bits)) ))
    else
      mask+="0"
    fi
    (( i < 3 )) && mask+="."
  done
  echo "$mask"
}

# Detectar la versión más reciente disponible de Alpine Linux netboot
detect_alpine_version() {
  for ver in 3.25 3.24 3.23 3.22 3.21; do
    if curl -fsSLI "https://dl-cdn.alpinelinux.org/alpine/v${ver}/releases/${ALPINE_ARCH}/netboot/vmlinuz-lts" >/dev/null 2>&1; then
      echo "$ver"
      return 0
    fi
  done
  return 1
}

# === BANNER Y MENÚ ===
clear
echo -e "${CYAN}${BOLD}"
echo "================================================================"
echo "           REINSTALADOR LIMPIO DE VPS (KVM / CLOUD)             "
echo "================================================================"
echo -e "${NC}${GREEN}  Telegram Grupo    :${NC} ${TELEGRAM_GROUP}"
echo -e "${YELLOW}  Donaciones PayPal :${NC} ${PAYPAL_EMAIL}"
echo -e "${BLUE}  GitHub            :${NC} ${GITHUB_REPO}"
echo -e "${CYAN}================================================================${NC}"
echo -e "  Arquitectura detectada: ${BOLD}${IMG_ARCH}${NC}"
echo ""
echo -e "${BOLD}  Selecciona el sistema operativo limpio a instalar:${NC}"
echo ""
echo -e "   ${GREEN}1)${NC} Ubuntu 26.04 LTS (Resolute Raccoon) ${YELLOW}[Más reciente]${NC}"
echo -e "   ${GREEN}2)${NC} Ubuntu 24.04 LTS (Noble Numbat)"
echo -e "   ${GREEN}3)${NC} Ubuntu 22.04 LTS (Jammy Jellyfish)"
echo -e "   ${BLUE}4)${NC} Debian 13 (Trixie)                 ${YELLOW}[Más reciente]${NC}"
echo -e "   ${BLUE}5)${NC} Debian 12 (Bookworm)"
echo ""
echo -e "   ${RED}0)${NC} Salir"
echo -e "${CYAN}================================================================${NC}"
read -rp "Elige una opción [0-5]: " OS_CHOICE

IMG_URL_FALLBACK=""
case "$OS_CHOICE" in
  1)
    OS_NAME="ubuntu"
    OS_LABEL="Ubuntu 26.04 LTS (Resolute Raccoon)"
    IMG_FORMAT="qcow2"
    IMG_URL="https://cloud-images.ubuntu.com/releases/26.04/release/ubuntu-26.04-server-cloudimg-${IMG_ARCH}.img"
    IMG_URL_FALLBACK="https://cloud-images.ubuntu.com/resolute/current/resolute-server-cloudimg-${IMG_ARCH}.img"
    ;;
  2)
    OS_NAME="ubuntu"
    OS_LABEL="Ubuntu 24.04 LTS (Noble Numbat)"
    IMG_FORMAT="qcow2"
    IMG_URL="https://cloud-images.ubuntu.com/releases/24.04/release/ubuntu-24.04-server-cloudimg-${IMG_ARCH}.img"
    IMG_URL_FALLBACK="https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-${IMG_ARCH}.img"
    ;;
  3)
    OS_NAME="ubuntu"
    OS_LABEL="Ubuntu 22.04 LTS (Jammy Jellyfish)"
    IMG_FORMAT="qcow2"
    IMG_URL="https://cloud-images.ubuntu.com/releases/22.04/release/ubuntu-22.04-server-cloudimg-${IMG_ARCH}.img"
    IMG_URL_FALLBACK="https://cloud-images.ubuntu.com/jammy/current/jammy-server-cloudimg-${IMG_ARCH}.img"
    ;;
  4)
    OS_NAME="debian"
    OS_LABEL="Debian 13 (Trixie)"
    IMG_FORMAT="raw"
    IMG_URL="https://cloud.debian.org/images/cloud/trixie/latest/debian-13-generic-${IMG_ARCH}.raw"
    ;;
  5)
    OS_NAME="debian"
    OS_LABEL="Debian 12 (Bookworm)"
    IMG_FORMAT="raw"
    IMG_URL="https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-${IMG_ARCH}.raw"
    ;;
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

# === DETECCIÓN AUTOMÁTICA DE RED Y DISCO ===
NET_IFACE=$(ip route show default | awk '/default/ {print $5; exit}')
GATEWAY=$(ip route show default | awk '/default/ {print $3; exit}')
IP_CIDR=$(ip -4 addr show dev "$NET_IFACE" | awk '/inet / {print $2; exit}')
IP_ADDR="${IP_CIDR%/*}"
IP_PREFIX="${IP_CIDR#*/}"
NETMASK=$(cidr_to_netmask "$IP_PREFIX")

ROOT_PART=$(findmnt -n -o SOURCE /)
ROOT_PKNAME=$(lsblk -no pkname "$ROOT_PART" | head -n1)
if [[ -z "$ROOT_PKNAME" ]]; then
  echo -e "${RED}[ERROR] No se pudo detectar el disco principal desde $ROOT_PART.${NC}"
  exit 1
fi
ROOT_DISK="/dev/${ROOT_PKNAME}"

# Parámetro IP para el kernel de Alpine
if [[ "$IP_PREFIX" == "32" ]]; then
  ALPINE_IP_PARAM="ip=dhcp"
  USE_DHCP="yes"
else
  ALPINE_IP_PARAM="ip=${IP_ADDR}::${GATEWAY}:${NETMASK}:vps:eth0:off:1.1.1.1:8.8.8.8"
  USE_DHCP="no"
fi

# === CONFIRMACIÓN FINAL ===
echo ""
echo -e "${CYAN}================================================================${NC}"
echo -e "${BOLD}  RESUMEN DE FORMATEO${NC}"
echo -e "${CYAN}================================================================${NC}"
echo -e "  Sistema nuevo : ${GREEN}${OS_LABEL}${NC}"
echo -e "  Imagen oficial: ${IMG_URL}"
echo -e "  Disco destino : ${RED}${BOLD}${ROOT_DISK} (SE BORRARÁ TODO EL DISCO)${NC}"
echo -e "  Red detectada : ${IP_CIDR} | Gateway: ${GATEWAY} (${NET_IFACE})"
echo -e "  Usuario SSH   : ${BOLD}root${NC}"
echo -e "  Clave nueva   : ${YELLOW}(Configurada)${NC}"
echo -e "${CYAN}================================================================${NC}"
read -rp "Escribe 'SI' en mayúsculas para iniciar el formateo: " CONFIRM
if [[ "$CONFIRM" != "SI" ]]; then
  echo "Cancelado por el usuario."
  exit 0
fi

# === VERIFICAR DISPONIBILIDAD DE LA IMAGEN REMOTA ===
echo -e "${YELLOW}[1/4] Verificando disponibilidad de la imagen oficial...${NC}"
if ! curl -fsSLI "$IMG_URL" >/dev/null 2>&1; then
  if [[ -n "$IMG_URL_FALLBACK" ]] && curl -fsSLI "$IMG_URL_FALLBACK" >/dev/null 2>&1; then
    IMG_URL="$IMG_URL_FALLBACK"
    echo -e "${YELLOW}Usando espejo oficial alternativo: ${IMG_URL}${NC}"
  else
    echo -e "${RED}[ERROR] No se pudo acceder a la imagen oficial: $IMG_URL${NC}"
    echo "Verifica tu conexión a internet o prueba otra versión."
    exit 1
  fi
fi

# === DETECTAR Y DESCARGAR ALPINE LINUX NETBOOT ===
ALPINE_VER=$(detect_alpine_version) || {
  echo -e "${RED}[ERROR] No se pudo contactar con el repositorio de Alpine Linux.${NC}"
  exit 1
}

WORK_DIR="/boot/reinstall"
rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"

ALPINE_BASE="https://dl-cdn.alpinelinux.org/alpine/v${ALPINE_VER}/releases/${ALPINE_ARCH}/netboot"
echo -e "${YELLOW}[2/4] Descargando entorno temporal Alpine Linux ${ALPINE_VER} en RAM...${NC}"
curl -fL --progress-bar "${ALPINE_BASE}/vmlinuz-lts" -o "${WORK_DIR}/vmlinuz"
curl -fL --progress-bar "${ALPINE_BASE}/initramfs-lts" -o "${WORK_DIR}/initramfs-orig"

# === CONSTRUIR OVERLAY (apkovl) E INCRUSTARLO EN EL INITRAMFS ===
echo -e "${YELLOW}[3/4] Empaquetando configuración y Fase 2 dentro del initramfs...${NC}"
OVL_TMP=$(mktemp -d)
CPIO_TMP=$(mktemp -d)
trap 'rm -rf "$OVL_TMP" "$CPIO_TMP"' EXIT

mkdir -p "$OVL_TMP/etc/local.d" "$OVL_TMP/etc/runlevels/default"
touch "$OVL_TMP/etc/.default_boot_services"

cat > "$OVL_TMP/etc/resolv.conf" <<EOF
nameserver 1.1.1.1
nameserver 8.8.8.8
EOF

ESCAPED_PASS=$(printf '%s' "$NEW_ROOT_PASS" | sed "s/'/'\\\\''/g")
cat > "$OVL_TMP/etc/reinstall.env" <<EOF
OS_NAME="${OS_NAME}"
OS_LABEL="${OS_LABEL}"
IMG_FORMAT="${IMG_FORMAT}"
IMG_URL="${IMG_URL}"
NEW_ROOT_PASS='${ESCAPED_PASS}'
ROOT_DISK="${ROOT_DISK}"
NET_IFACE="${NET_IFACE}"
IP_CIDR="${IP_CIDR}"
IP_ADDR="${IP_ADDR}"
NETMASK="${NETMASK}"
GATEWAY="${GATEWAY}"
USE_DHCP="${USE_DHCP}"
GITHUB_REPO="${GITHUB_REPO}"
PAYPAL_EMAIL="${PAYPAL_EMAIL}"
TELEGRAM_GROUP="${TELEGRAM_GROUP}"
EOF

# Obtener stage2.sh (local si existe junto a reinstall.sh; si no, desde GitHub)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || echo "")"
if [[ -n "$SCRIPT_DIR" && -f "${SCRIPT_DIR}/stage2.sh" ]]; then
  cp "${SCRIPT_DIR}/stage2.sh" "$OVL_TMP/etc/local.d/reinstall.start"
else
  curl -fsSL "${GITHUB_RAW}/stage2.sh" -o "$OVL_TMP/etc/local.d/reinstall.start"
fi
chmod +x "$OVL_TMP/etc/local.d/reinstall.start"

ln -s /etc/init.d/local "$OVL_TMP/etc/runlevels/default/local"

tar -czf "${CPIO_TMP}/reinstall.apkovl.tar.gz" -C "$OVL_TMP" .
(cd "$CPIO_TMP" && echo "reinstall.apkovl.tar.gz" | cpio -o -H newc --quiet | gzip -9) > "${WORK_DIR}/overlay.cpio.gz"
cat "${WORK_DIR}/initramfs-orig" "${WORK_DIR}/overlay.cpio.gz" > "${WORK_DIR}/initramfs"
rm -f "${WORK_DIR}/initramfs-orig" "${WORK_DIR}/overlay.cpio.gz"

# === CONFIGURAR GRUB ===
echo -e "${YELLOW}[4/4] Configurando arranque GRUB hacia la memoria RAM...${NC}"
BOOT_PREFIX="/boot/reinstall"
if findmnt -n /boot >/dev/null 2>&1; then
  BOOT_PREFIX="/reinstall"
fi

# Asegurar GRUB_DEFAULT=saved para que grub-reboot funcione en todos los proveedores
if [[ -f /etc/default/grub ]]; then
  cp /etc/default/grub /etc/default/grub.reinstall.bak
  if grep -q '^GRUB_DEFAULT=' /etc/default/grub; then
    sed -i 's/^GRUB_DEFAULT=.*/GRUB_DEFAULT=saved/' /etc/default/grub
  else
    echo 'GRUB_DEFAULT=saved' >> /etc/default/grub
  fi
fi

cat > /etc/grub.d/40_reinstall <<EOF
#!/bin/sh
exec tail -n +3 \$0
menuentry "VPS Reinstaller (RAM)" {
    linux ${BOOT_PREFIX}/vmlinuz modules=loop,squashfs,sd-mod,usb-storage,virtio_blk,virtio_net,virtio_scsi,nvme,ext4 alpine_repo=https://dl-cdn.alpinelinux.org/alpine/v${ALPINE_VER}/main modloop=${ALPINE_BASE}/modloop-lts ${ALPINE_IP_PARAM} apkovl=/reinstall.apkovl.tar.gz console=tty0 console=ttyS0,115200n8
    initrd ${BOOT_PREFIX}/initramfs
}
EOF
chmod +x /etc/grub.d/40_reinstall

if command -v update-grub >/dev/null 2>&1; then
  update-grub
elif command -v grub-mkconfig >/dev/null 2>&1; then
  grub-mkconfig -o /boot/grub/grub.cfg
elif command -v grub2-mkconfig >/dev/null 2>&1; then
  grub2-mkconfig -o /boot/grub2/grub.cfg
else
  echo -e "${RED}[ERROR] No se encontró update-grub ni grub-mkconfig.${NC}"
  exit 1
fi

if command -v grub-reboot >/dev/null 2>&1; then
  grub-reboot "VPS Reinstaller (RAM)"
elif command -v grub2-reboot >/dev/null 2>&1; then
  grub2-reboot "VPS Reinstaller (RAM)"
else
  echo -e "${RED}[ERROR] No se encontró grub-reboot.${NC}"
  exit 1
fi

echo ""
echo -e "${GREEN}${BOLD}================================================================${NC}"
echo -e "${GREEN}${BOLD}  ¡PREPARACIÓN COMPLETADA CON ÉXITO!${NC}"
echo -e "${GREEN}${BOLD}================================================================${NC}"
echo -e "  El VPS se reiniciará en ${YELLOW}5 segundos${NC} para instalar ${BOLD}${OS_LABEL}${NC}."
echo -e "  El proceso tarda entre ${BOLD}3 y 7 minutos${NC} según la velocidad del servidor."
echo -e "  Luego conéctate por SSH como ${BOLD}root${NC} con tu nueva contraseña."
echo ""
echo -e "  Telegram : ${CYAN}${TELEGRAM_GROUP}${NC}"
echo -e "  PayPal   : ${YELLOW}${PAYPAL_EMAIL}${NC}"
echo -e "  GitHub   : ${BLUE}${GITHUB_REPO}${NC}"
echo -e "${GREEN}${BOLD}================================================================${NC}"
sleep 5
reboot
