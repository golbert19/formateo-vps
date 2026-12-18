#!/bin/sh
# ==============================================================================
#  VPS CLEAN REINSTALLER - FASE 2 (Ejecución desatendida en RAM / Alpine Linux)
# ------------------------------------------------------------------------------
#  Repositorio GitHub : https://github.com/golbert19/formateo-vps
#  Grupo de Telegram  : https://t.me/vpsgratis2026
#  Donaciones PayPal  : golbert92serviciosgenerales@gmail.com
# ==============================================================================

set -eu

# Redirigir salida a consola (visible en VNC del proveedor VPS)
exec > /dev/console 2>&1

echo ""
echo "================================================================"
echo "  VPS CLEAN REINSTALLER - FASE 2 INICIADA EN MEMORIA RAM        "
echo "  GitHub  : https://github.com/golbert19/formateo-vps           "
echo "  Telegram: https://t.me/vpsgratis2026                          "
echo "  PayPal  : golbert92serviciosgenerales@gmail.com               "
echo "================================================================"
echo ""

# Cargar variables de la Fase 1
. /etc/reinstall.env

# Esperar unos segundos a que la red esté operativa
sleep 5

cat > /etc/resolv.conf <<EOF
nameserver 1.1.1.1
nameserver 8.8.8.8
EOF

# Habilitar repositorio community para cloud-utils-growpart y qemu-img
ALPINE_REPO_BASE=$(awk 'NR==1{print $1}' /etc/apk/repositories | sed 's|/main$||')
if [ -n "$ALPINE_REPO_BASE" ]; then
  echo "${ALPINE_REPO_BASE}/community" >> /etc/apk/repositories
fi

echo "[1/5] Instalando utilidades necesarias en RAM..."
apk update
apk add --no-cache curl qemu-img e2fsprogs cloud-utils-growpart sfdisk parted util-linux

# === 1. VOLCAR LA IMAGEN OFICIAL AL DISCO ===
echo "[2/5] Descargando y escribiendo ${OS_LABEL} en ${ROOT_DISK}..."
if [ "$IMG_FORMAT" = "qcow2" ]; then
  curl -fL --retry 3 "$IMG_URL" -o /tmp/os.img
  qemu-img convert -f qcow2 -O raw /tmp/os.img "$ROOT_DISK"
  rm -f /tmp/os.img
else
  # Imágenes RAW (Debian): escritura directa al disco
  curl -fL --retry 3 "$IMG_URL" | dd of="$ROOT_DISK" bs=4M conv=fsync
fi

sync
partprobe "$ROOT_DISK" || true
sleep 3

# === 2. DETECTAR PARTICIÓN ROOT Y EXPANDIR AL 100% DEL DISCO ===
echo "[3/5] Expandiendo partición principal al tamaño total del disco..."
ROOT_PART=$(lsblk -lnpo NAME,FSTYPE "$ROOT_DISK" | awk '$2=="ext4" {print $1}' | tail -n1)
if [ -z "$ROOT_PART" ]; then
  echo "[ERROR] No se encontró una partición ext4 en $ROOT_DISK."
  exit 1
fi

PART_NUM=$(echo "$ROOT_PART" | grep -oE '[0-9]+$')
growpart "$ROOT_DISK" "$PART_NUM" || true
e2fsck -fy "$ROOT_PART" || true
resize2fs "$ROOT_PART"

# === 3. MONTAR SISTEMA NUEVO Y PERSONALIZAR ===
echo "[4/5] Configurando contraseña root, SSH y red en el sistema nuevo..."
mkdir -p /mnt/newos
mount "$ROOT_PART" /mnt/newos

# Desactivar cloud-init para evitar que sobrescriba la red o bloquee root
mkdir -p /mnt/newos/etc/cloud
touch /mnt/newos/etc/cloud/cloud-init.disabled

# Desbloquear usuario root y cambiar contraseña
chroot /mnt/newos passwd -u root 2>/dev/null || true
printf 'root:%s\n' "$NEW_ROOT_PASS" | chroot /mnt/newos chpasswd

# Habilitar acceso SSH como root con contraseña
mkdir -p /mnt/newos/etc/ssh/sshd_config.d
rm -f /mnt/newos/etc/ssh/sshd_config.d/50-cloud-init.conf \
      /mnt/newos/etc/ssh/sshd_config.d/60-cloudimg-settings.conf \
      /mnt/newos/etc/ssh/sshd_config.d/50-redhat.conf

cat > /mnt/newos/etc/ssh/sshd_config.d/99-vps-reinstaller.conf <<EOF
PermitRootLogin yes
PasswordAuthentication yes
KbdInteractiveAuthentication yes
EOF

if [ -f /mnt/newos/etc/ssh/sshd_config ]; then
  sed -i 's/^#*PermitRootLogin.*/PermitRootLogin yes/' /mnt/newos/etc/ssh/sshd_config
  sed -i 's/^#*PasswordAuthentication.*/PasswordAuthentication yes/' /mnt/newos/etc/ssh/sshd_config
fi

# === 4. CONFIGURAR RED ===
if [ "$OS_NAME" = "ubuntu" ]; then
  mkdir -p /mnt/newos/etc/netplan
  rm -f /mnt/newos/etc/netplan/*.yaml
  if [ "$USE_DHCP" = "yes" ]; then
    cat > /mnt/newos/etc/netplan/01-netcfg.yaml <<EOF
network:
  version: 2
  ethernets:
    all-en:
      match:
        name: "e*"
      dhcp4: true
      nameservers:
        addresses: [1.1.1.1, 8.8.8.8]
EOF
  else
    cat > /mnt/newos/etc/netplan/01-netcfg.yaml <<EOF
network:
  version: 2
  ethernets:
    all-en:
      match:
        name: "e*"
      addresses:
        - ${IP_CIDR}
      routes:
        - to: default
          via: ${GATEWAY}
      nameservers:
        addresses: [1.1.1.1, 8.8.8.8]
EOF
  fi
  chmod 600 /mnt/newos/etc/netplan/01-netcfg.yaml
else
  # Debian: configurar tanto systemd-networkd (universal e*) como /etc/network/interfaces
  mkdir -p /mnt/newos/etc/network /mnt/newos/etc/systemd/network
  IFACES="eth0 ens3 enp1s0 ens18"
  case " $IFACES " in
    *" ${NET_IFACE} "*) ;;
    *) IFACES="${NET_IFACE} ${IFACES}" ;;
  esac

  if [ "$USE_DHCP" = "yes" ]; then
    {
      echo "auto lo"
      echo "iface lo inet loopback"
      echo ""
      echo "allow-hotplug ${IFACES}"
      for iface in $IFACES; do
        echo "iface ${iface} inet dhcp"
      done
    } > /mnt/newos/etc/network/interfaces

    cat > /mnt/newos/etc/systemd/network/10-vps.network <<EOF
[Match]
Name=e*

[Network]
DHCP=ipv4
DNS=1.1.1.1
DNS=8.8.8.8
EOF
  else
    {
      echo "auto lo"
      echo "iface lo inet loopback"
      echo ""
      echo "allow-hotplug ${IFACES}"
      for iface in $IFACES; do
        echo "iface ${iface} inet static"
        echo "    address ${IP_CIDR}"
        echo "    gateway ${GATEWAY}"
        echo "    dns-nameservers 1.1.1.1 8.8.8.8"
        echo ""
      done
    } > /mnt/newos/etc/network/interfaces

    cat > /mnt/newos/etc/systemd/network/10-vps.network <<EOF
[Match]
Name=e*

[Network]
Address=${IP_CIDR}
Gateway=${GATEWAY}
DNS=1.1.1.1
DNS=8.8.8.8
EOF
  fi

  cat > /mnt/newos/etc/resolv.conf <<EOF
nameserver 1.1.1.1
nameserver 8.8.8.8
EOF
fi

# Mensaje de bienvenida (MOTD) con créditos
cat > /mnt/newos/etc/motd <<EOF

================================================================
  VPS reinstalado limpiamente con: ${OS_LABEL}
----------------------------------------------------------------
  Repositorio GitHub : ${GITHUB_REPO}
  Grupo de Telegram  : ${TELEGRAM_GROUP}
  Donaciones PayPal  : ${PAYPAL_EMAIL}
================================================================

EOF

# === 5. DESMONTAR Y REINICIAR AL SISTEMA LIMPIO ===
echo "[5/5] Instalación completada. Reiniciando hacia ${OS_LABEL}..."
sync
umount /mnt/newos
sleep 2
reboot -f
