#!/bin/sh
# ==============================================================================
#  VPS CLEAN REINSTALLER v3 - FASE 2 (Ejecución desatendida en RAM / Alpine)
# ------------------------------------------------------------------------------
#  Repositorio GitHub : https://github.com/golbert19/formateo-vps
#  Grupo de Telegram  : https://t.me/vpsgratis2026
#  Donaciones PayPal  : golbert92serviciosgenerales@gmail.com
# ==============================================================================

set -eu

echo ""
echo "================================================================"
echo "  VPS CLEAN REINSTALLER v3 - FASE 2 INICIADA EN MEMORIA RAM     "
echo "  GitHub  : https://github.com/golbert19/formateo-vps           "
echo "  Telegram: https://t.me/vpsgratis2026                          "
echo "  PayPal  : golbert92serviciosgenerales@gmail.com               "
echo "================================================================"
echo ""

# Cargar variables de la Fase 1
. /etc/reinstall.env

# Ampliar tmpfs en RAM al 90% para evitar errores de espacio al descargar Ubuntu en VPS de 1 GB
mount -o remount,size=90% / 2>/dev/null || true
mount -o remount,size=90% /tmp 2>/dev/null || true

# Asegurar DNS y esperar conectividad
cat > /etc/resolv.conf <<EOF
nameserver 1.1.1.1
nameserver 8.8.8.8
EOF

echo "[0/6] Verificando conectividad de red en RAM..."
for i in 1 2 3 4 5 6 7 8 9 10; do
  if ping -c 1 -W 2 1.1.1.1 >/dev/null 2>&1; then
    break
  fi
  sleep 2
done

# Si por algún motivo no hay ruta y es IP estática, configurar manualmente
if ! ping -c 1 -W 2 1.1.1.1 >/dev/null 2>&1 && [ "$USE_DHCP" != "yes" ]; then
  NIC=$(ip -o link show | awk -F': ' '$2 != "lo" {print $2; exit}')
  if [ -n "$NIC" ]; then
    ip link set "$NIC" up || true
    ip addr add "$IP_CIDR" dev "$NIC" 2>/dev/null || true
    ip route add default via "$GATEWAY" dev "$NIC" onlink 2>/dev/null || ip route add default via "$GATEWAY" 2>/dev/null || true
  fi
fi

# Habilitar repositorio community (necesario para qemu-img, etc.)
ALPINE_REPO_BASE=$(awk 'NR==1{print $1}' /etc/apk/repositories | sed 's|/main$||')
if [ -n "$ALPINE_REPO_BASE" ]; then
  grep -q "/community" /etc/apk/repositories || echo "${ALPINE_REPO_BASE}/community" >> /etc/apk/repositories
fi

echo "[1/6] Instalando utilidades y habilitando SSH temporal de monitoreo en RAM..."
apk update
apk add --no-cache dropbear curl ca-certificates e2fsprogs e2fsprogs-extra parted sfdisk lsblk util-linux qemu-img

# Habilitar SSH temporal en puerto 22 durante el formateo para ver el log en vivo
printf 'root:%s\n' "$NEW_ROOT_PASS" | chpasswd 2>/dev/null || true
cat > /etc/motd <<EOF

================================================================
  FORMATEO EN PROGRESO: Instalando ${OS_LABEL}
  Ejecuta: tail -f /tmp/reinstall.log  para ver el avance en vivo
----------------------------------------------------------------
  Telegram : ${TELEGRAM_GROUP}
  PayPal   : ${PAYPAL_EMAIL}
================================================================

EOF
mkdir -p /etc/dropbear
dropbear -R -p 22 2>/dev/null || true

# === 2. VOLCAR LA IMAGEN OFICIAL AL DISCO ===
echo "[2/6] Descargando y escribiendo ${OS_LABEL} en ${ROOT_DISK}..."
if [ "$IMG_FORMAT" = "qcow2" ]; then
  curl -fL --retry 3 --progress-bar "$IMG_URL" -o /tmp/os.img
  echo "Convirtiendo y escribiendo imagen qcow2 en ${ROOT_DISK}..."
  qemu-img convert -f qcow2 -O raw /tmp/os.img "$ROOT_DISK"
  rm -f /tmp/os.img
else
  # Imágenes RAW (Debian): streaming directo al disco sin gastar RAM extra
  curl -fL --retry 3 "$IMG_URL" | dd of="$ROOT_DISK" bs=4M conv=fsync
fi

sync
partprobe "$ROOT_DISK" 2>/dev/null || true
mdev -s 2>/dev/null || true
sleep 3

# === 3. REPARAR GPT Y EXPANDIR PARTICIÓN ROOT AL 100% DEL DISCO ===
echo "[3/6] Expandiendo partición principal al 100% de ${ROOT_DISK}..."
# Reubicar tabla GPT secundaria al final del disco real
printf 'Fix\n' | parted ---pretend-input-tty "$ROOT_DISK" print >/dev/null 2>&1 || true
sfdisk --relocate gpt-bak-std "$ROOT_DISK" >/dev/null 2>&1 || true

# Detectar la partición ext4 más grande en el disco
ROOT_PART=$(lsblk -lnpo NAME,FSTYPE,SIZE -b "$ROOT_DISK" | awk '$2=="ext4" {print $3, $1}' | sort -n | tail -n1 | awk '{print $2}')
if [ -z "$ROOT_PART" ]; then
  echo "[ERROR] No se encontró una partición ext4 en $ROOT_DISK."
  lsblk -f "$ROOT_DISK" || true
  exit 1
fi
echo "Partición root detectada: ${ROOT_PART}"

PART_NUM=$(echo "$ROOT_PART" | grep -oE '[0-9]+$')
parted -s -f "$ROOT_DISK" resizepart "$PART_NUM" 100% || true
sync
partprobe "$ROOT_DISK" 2>/dev/null || true
mdev -s 2>/dev/null || true
sleep 2

e2fsck -fy "$ROOT_PART" || true
resize2fs "$ROOT_PART"

# === 4. MONTAR SISTEMA NUEVO, GENERAR LLAVES SSH Y CAMBIAR CLAVE ROOT ===
echo "[4/6] Configurando sistema nuevo (clave root, llaves SSH y acceso root)..."
mkdir -p /mnt/newos
mount "$ROOT_PART" /mnt/newos

# Bind-mount de /dev, /proc y /sys para que chroot y ssh-keygen funcionen al 100%
mount --bind /dev /mnt/newos/dev
mount --bind /dev/pts /mnt/newos/dev/pts 2>/dev/null || true
mount -t proc proc /mnt/newos/proc
mount -t sysfs sysfs /mnt/newos/sys

# Desactivar cloud-init para evitar que sobrescriba la red o bloquee root
mkdir -p /mnt/newos/etc/cloud
touch /mnt/newos/etc/cloud/cloud-init.disabled

# Desbloquear usuario root y aplicar nueva contraseña
chroot /mnt/newos usermod -U root 2>/dev/null || chroot /mnt/newos passwd -u root 2>/dev/null || true
printf 'root:%s\n' "$NEW_ROOT_PASS" | chroot /mnt/newos chpasswd

# CRÍTICO: Generar llaves de host SSH (las Cloud Images vienen sin ellas al desactivar cloud-init)
echo "Generando llaves de host SSH..."
chroot /mnt/newos ssh-keygen -A

# Habilitar acceso SSH como root con contraseña (prefijo 00- gana prioridad en OpenSSH)
mkdir -p /mnt/newos/etc/ssh/sshd_config.d
rm -f /mnt/newos/etc/ssh/sshd_config.d/50-cloud-init.conf \
      /mnt/newos/etc/ssh/sshd_config.d/60-cloudimg-settings.conf \
      /mnt/newos/etc/ssh/sshd_config.d/50-redhat.conf

cat > /mnt/newos/etc/ssh/sshd_config.d/00-vps-reinstaller.conf <<EOF
Port 22
PermitRootLogin yes
PasswordAuthentication yes
KbdInteractiveAuthentication yes
UsePAM yes
EOF

if [ -f /mnt/newos/etc/ssh/sshd_config ]; then
  sed -i 's/^#*PermitRootLogin.*/PermitRootLogin yes/' /mnt/newos/etc/ssh/sshd_config
  sed -i 's/^#*PasswordAuthentication.*/PasswordAuthentication yes/' /mnt/newos/etc/ssh/sshd_config
fi

# Asegurar que el servicio SSH arranque al iniciar el sistema
chroot /mnt/newos systemctl enable ssh.service 2>/dev/null || chroot /mnt/newos systemctl enable ssh.socket 2>/dev/null || true

# === 5. CONFIGURAR RED EN EL SISTEMA NUEVO ===
echo "[5/6] Configurando red (${USE_DHCP})..."
if [ -d /mnt/newos/etc/netplan ]; then
  rm -f /mnt/newos/etc/netplan/*.yaml
  if [ "$USE_DHCP" = "yes" ]; then
    cat > /mnt/newos/etc/netplan/01-netcfg.yaml <<EOF
network:
  version: 2
  renderer: networkd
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
  renderer: networkd
  ethernets:
    all-en:
      match:
        name: "e*"
      addresses:
        - ${IP_CIDR}
      routes:
        - to: default
          via: ${GATEWAY}
          on-link: true
      nameservers:
        addresses: [1.1.1.1, 8.8.8.8]
EOF
  fi
  chmod 600 /mnt/newos/etc/netplan/01-netcfg.yaml
fi

if [ "$OS_NAME" = "debian" ]; then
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

[Route]
Gateway=${GATEWAY}
GatewayOnLink=yes
EOF
  fi

  if [ ! -L /mnt/newos/etc/resolv.conf ]; then
    cat > /mnt/newos/etc/resolv.conf <<EOF
nameserver 1.1.1.1
nameserver 8.8.8.8
EOF
  fi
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

# === 6. DESMONTAR TODO Y REINICIAR AL SISTEMA LIMPIO ===
echo "[6/6] ¡Instalación completada! Reiniciando hacia ${OS_LABEL}..."
sync
umount /mnt/newos/dev/pts 2>/dev/null || true
umount /mnt/newos/dev 2>/dev/null || true
umount /mnt/newos/proc 2>/dev/null || true
umount /mnt/newos/sys 2>/dev/null || true
umount /mnt/newos
sync
sleep 2
reboot -f
