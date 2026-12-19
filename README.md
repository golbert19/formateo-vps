# Formateo VPS — Reinstalador Limpio v3 (Ubuntu & Debian)

Script en Bash para formatear y reinstalar cualquier VPS KVM (sin importar el sistema operativo actual) hacia una versión limpia usando **Cloud Images oficiales**, con generación automática de llaves SSH, monitoreo SSH en vivo durante la instalación y cambio de contraseña `root`.

## Sistemas Operativos Disponibles

- **Ubuntu 26.04 LTS** (Resolute Raccoon) — *Más reciente*
- **Ubuntu 24.04 LTS** (Noble Numbat)
- **Ubuntu 22.04 LTS** (Jammy Jellyfish)
- **Debian 13** (Trixie) — *Más reciente*
- **Debian 12** (Bookworm)

Compatible con arquitecturas `amd64 (x86_64)` y `arm64 (aarch64)`.

---

## Ejecución Rápida en cualquier VPS

Ejecuta este comando como `root` (`sudo -i`):

```bash
bash <(curl -sL https://raw.githubusercontent.com/golbert19/formateo-vps/main/reinstall.sh)
```

> Durante la reinstalación en RAM puedes conectarte por SSH (puerto 22) con tu nueva contraseña `root` y ejecutar `tail -f /tmp/reinstall.log` para ver el progreso en tiempo real.

---

## Requisitos

- Acceso `root` en el VPS actual.
- Virtualización completa (**KVM**, VMware, Xen HVM, Hyper-V). *No funciona en contenedores OpenVZ o LXC.*
- Al menos **1 GB de RAM** recomendado para imágenes `qcow2` de Ubuntu.

---

## Créditos y Donaciones

Si este proyecto te ayuda, únete a nuestra comunidad o apoya su mantenimiento:

- **Grupo de Telegram:** [https://t.me/vpsgratis2026](https://t.me/vpsgratis2026)
- **Donaciones PayPal:** `golbert92serviciosgenerales@gmail.com`
- **GitHub:** [https://github.com/golbert19/formateo-vps](https://github.com/golbert19/formateo-vps)
