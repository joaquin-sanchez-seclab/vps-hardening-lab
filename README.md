# vps-hardening-lab

Endurecimiento de un Ubuntu Server 26.04.1 tipo VPS, automatizado con Bash y cloud-init, con principios de zero trust y un mapeo orientativo al ENS, ISO/IEC 27001 y NIS2.

## Resultado

| Medida | Antes | Después |
| --- | --- | --- |
| Hardening index de Lynis | 58 | (paso 9) |
| Sugerencias de Lynis | 46 | (paso 9) |
| Entrar por SSH con contraseña | Permitido | Rechazado |
| Puertos abiertos | 22 | 2244, con cortafuegos y fail2ban |

## Entorno del laboratorio

| Componente | Versión |
| --- | --- |
| Anfitrión | Windows 11 Pro 26H2 (compilación 26300.10251) |
| VirtualBox | 7.2.20 r175154 |
| Ubuntu Server | 26.04.1 LTS, ISO verificada con SHA256 |
| Cliente SSH | OpenSSH_for_Windows 9.5p2, LibreSSL 3.8.2 |

## Cómo reproducirlo

1. Instala Ubuntu Server 26.04.1 en una máquina nueva.
2. Copia tu clave pública a ~/.ssh/authorized_keys.
3. Ejecuta: sudo ./hardening.sh tu_usuario
4. Reinicia y entra por el puerto 2244.

## Qué hace, paso a paso

### 1. Instalación verificada

Ubuntu Server 26.04.1 LTS en una VM de VirtualBox 7.2, aislada del anfitrión: sin portapapeles compartido, sin arrastrar y soltar, sin carpetas compartidas, sin audio, sin USB y sin disquete. Red NAT con reenvío de puertos solo en `127.0.0.1` (2222 → 22 y 2223 → 2244), así que ningún otro equipo de mi red puede llegar a la VM. La administro con una cuenta nominal (`jsanchez`) que solo está en el grupo `sudo`.

Por qué la 26.04.1: es la LTS más reciente, con soporte hasta 2031, y trae piezas de seguridad modernas con las que trabajo en el proyecto: sudo-rs (sudo en Rust), coreutils en Rust, /tmp en RAM, OpenSSH 10.2 con penalizaciones por origen y hora autenticada con NTS.

Cómo lo comprobé:

- El hash SHA256 de la ISO coincide con el publicado por Ubuntu (`Get-FileHash` → `True`).
- En la primera conexión SSH, la huella ED25519 que mostró mi PC coincide con la del servidor (`ssh-keygen -lf`). Así descarto que haya alguien en medio.

![Hash de la ISO verificado](evidencias/paso01-hash-true.png)

![Huella ED25519 comparada en el PC y en el servidor](evidencias/paso01-huellas.png)

### 2. Medición inicial con Lynis

Auditoría con Lynis 3.1.6 sobre la instalación recién actualizada, antes de tocar nada: **Hardening index 58** y **46 sugerencias**, en 256 pruebas. Lynis no encontró cortafuegos activo, ni sistema de detección de intrusos, ni antivirus. Los informes completos están en [informes/](informes/).

![Resumen de Lynis antes de endurecer](evidencias/paso02-lynis-antes.png)

### 3. SSH solo con clave

Configuración en `/etc/ssh/sshd_config.d/01-hardening.conf`. Empieza por `01-` para leerse antes que el `50-cloud-init.conf` del instalador, que dice `PasswordAuthentication yes`: en SSH gana el primer valor que se lee.

```ini
Port 2244
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
MaxAuthTries 3
LoginGraceTime 30
X11Forwarding no
AllowUsers jsanchez
```

Una contraseña se puede adivinar o robar. Una clave ed25519 no se puede adivinar y la privada nunca sale de mi PC, así que el servidor solo acepta claves. Las contraseñas locales, que sigue pidiendo sudo, deben tener al menos 12 caracteres (pam_pwquality) y caducan a los 90 días (chage).

Cómo lo comprobé:

- `sshd -T` muestra `passwordauthentication no` aunque el fichero del instalador diga `yes`.
- Forzar la entrada con contraseña da `Permission denied (publickey)`.
- `passwd` rechaza una contraseña de 6 caracteres.

![Configuración efectiva de SSH: el 01- gana al 50-](evidencias/paso03-sshd-T.png)

![Entrada con contraseña rechazada](evidencias/paso03-password-denegada.png)

![pwquality rechaza una contraseña corta](evidencias/paso03-pwquality.png)

### 4. umask y permisos
### 5. Cortafuegos y fail2ban
### 6. /tmp sin ejecución
### 7. Auditoría y actualizaciones
### 8. Automatización con hardening.sh
### 9. Medición final
### 10. Principios de zero trust

## Decisiones y contrapartidas

Ver [decisiones.md](decisiones.md).

## Gobierno, riesgo y cumplimiento

Ver la carpeta [grc](grc/).

## Lo que aprendí

## Próximos pasos