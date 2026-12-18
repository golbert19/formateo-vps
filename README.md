# VPS Clean Reinstaller (Ubuntu 26.04 / 24.04 / 22.04 & Debian 13 / 12)

Script en Bash para formatear y reinstalar cualquier VPS KVM (sin importar el sistema operativo actual) hacia una instalación limpia usando **Cloud Images oficiales** y cambiando la contraseña `root` de forma automática.

## Sistemas Operativos Incluidos

- **Ubuntu 26.04 LTS** (Resolute Raccoon) — *Más reciente*
- **Ubuntu 24.04 LTS** (Noble Numbat)
- **Ubuntu 22.04 LTS** (Jammy Jellyfish)
- **Debian 13** (Trixie) — *Más reciente*
- **Debian 12** (Bookworm)

Compatible con arquitecturas `amd64 (x86_64)` y `arm64 (aarch64)`.

---

## Instalación en tu repositorio de GitHub

1. Crea un repositorio público en GitHub (por ejemplo: `vps-reinstaller`).
2. Sube los archivos `reinstall.sh`, `stage2.sh` y `README.md`.
3. Abre `reinstall.sh` y edita las dos líneas superiores:
   ```bash
   GITHUB_RAW="https://raw.githubusercontent.com/TU_USUARIO/vps-reinstaller/main"
   DEFAULT_ROOT_PASS="TuClavePorDefecto2026!"
   ```
4. Ejecuta el script en cualquier VPS con acceso `root`:
   ```bash
   bash <(curl -sL https://raw.githubusercontent.com/TU_USUARIO/vps-reinstaller/main/reinstall.sh)
   ```

---

## Requisitos

- Acceso `root` en el VPS actual.
- Virtualización completa (**KVM**, VMware, Xen HVM, Hyper-V). *No funciona en contenedores OpenVZ o LXC.*
- Al menos **1 GB de RAM** recomendado para imágenes `qcow2` de Ubuntu.

---

## Créditos y Donaciones

Si este script te resulta útil, puedes unirte a la comunidad o apoyar el proyecto:

- **Grupo de Telegram:** [https://t.me/vpsgratis2026](https://t.me/vpsgratis2026)
- **Donaciones PayPal:** `golbert92serviciosgenerales@gmail.com`
