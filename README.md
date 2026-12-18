# Formateo VPS — Reinstalador Limpio (Ubuntu & Debian)

Script en Bash para formatear y reinstalar cualquier VPS KVM (sin importar el sistema operativo actual) hacia una versión limpia usando **Cloud Images oficiales** y cambiando la contraseña `root` de forma automática.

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

> Si dejas la contraseña vacía al ejecutar el script, se asignará automáticamente la clave por defecto configurada en `reinstall.sh` (`VpsGratis2026!`).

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
