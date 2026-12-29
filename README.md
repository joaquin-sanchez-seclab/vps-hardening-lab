# vps-hardening-lab

Simulación de un VPS en VirtualBox: un Ubuntu Server 26.04.1 endurecido paso a paso, medido con Lynis antes y después, y automatizado con Bash y cloud-init. Incluye principios de zero trust y un mapeo orientativo al ENS e ISO/IEC 27001.

## Resultado

Medido con Lynis 3.1.6 antes de endurecer y después de aplicar solo `hardening.sh`
sobre una instalación limpia.

| Medida | Antes | Después |
| --- | --- | --- |
| Hardening index de Lynis | 58 | **68** |
| Sugerencias de Lynis | 46 | 35 |
| Avisos (warnings) de Lynis | 1 | 1 |
| Cortafuegos | No | ufw: solo entra el 2244 |
| Detección de intrusos | No | fail2ban y auditd |
| Entrar por SSH con contraseña | Permitido | Rechazado |
| Puertos abiertos | 22 | 2244 |

El aviso que quedaba era PKGS-7392: un parche de seguridad de `sudo` publicado
después de ejecutar el script. Lo instaló unattended-upgrades y, al volver a
medir, Lynis dio 0 avisos y un índice de 73.

## Resumen: medida, ataque y prueba

| Medida | Ataque que frena | Cómo lo comprobé |
| --- | --- | --- |
| SSH solo con clave, sin root | Contraseñas robadas o adivinadas | Entrar con contraseña da `Permission denied (publickey)` |
| Contraseñas de 12 caracteres | Contraseñas débiles | `passwd` rechaza una corta |
| umask 027 y lista de SUID | Leer ficheros ajenos y escalar a root | Permisos de un fichero nuevo y `suid-base.txt` |
| ufw: solo entra el 2244 | Acceso a servicios no previstos | El puerto 22 no responde |
| fail2ban | Fuerza bruta | 3 intentos fallidos y la IP queda bloqueada |
| /tmp y /dev/shm sin ejecución | Malware en carpetas temporales | Un programa en /tmp da `Permission denied` |
| auditd | Cambios sin rastro | `auid=jsanchez` al crear un usuario con sudo |
| Actualizaciones automáticas | Vulnerabilidades conocidas | Instaló un parche de `sudo` |
| sudo sin caché y sesiones de 15 min | Sesiones abandonadas | Dos `sudo` seguidos piden contraseña |

## Entorno del laboratorio

| Componente | Versión |
| --- | --- |
| Anfitrión | Windows 11 Pro 26H2 (compilación 26300.10251) |
| VirtualBox | 7.2.20 r175154 |
| Ubuntu Server | 26.04.1 LTS, ISO verificada con SHA256 |
| Cliente SSH | OpenSSH_for_Windows 9.5p2, LibreSSL 3.8.2 |

## Cómo reproducirlo

1. Instala Ubuntu Server 26.04.1 en una máquina nueva, con OpenSSH.
2. Copia tu clave pública a `~/.ssh/authorized_keys` de tu usuario.
3. Copia `hardening.sh` al servidor y ejecuta: `sudo bash hardening.sh tu_usuario`
4. Reinicia con `sudo reboot` y entra por el puerto 2244.

### En la nube, con cloud-init

Pega [user-data.yaml](user-data.yaml) en el campo *user data* al crear el servidor,
con tu usuario y tu clave pública. En el primer arranque crea el usuario, descarga
`hardening.sh` de un commit concreto, comprueba su SHA256 y solo lo ejecuta si coincide.

Validado con `cloud-init schema`; no lo he desplegado todavía en un proveedor real.

![user-data.yaml validado](evidencias/extra-cloud-init-valido.png)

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

La 26.04 no define `UMASK` en `/etc/login.defs`, así que el sistema usaba el valor por defecto: los ficheros nuevos eran legibles por cualquier usuario (umask efectiva `0002`). Añadí `UMASK 027`, que aplica el módulo `pam_umask` al iniciar sesión. Con el grupo privado de Ubuntu queda en `0007`: los ficheros nacen con `-rw-rw----` y las carpetas con `drwxrwx---`, sin ningún permiso para otros.

Revisé los permisos de lo que ya existía:

| Fichero | Permisos encontrados | Esperados | ¿Corregido? |
| --- | --- | --- | --- |
| /home/jsanchez | drwxr-x--- | 750 | No hacía falta (HOME_MODE 0750) |
| /etc/passwd | -rw-r--r-- root root | 644 | No hacía falta |
| /etc/shadow | -rw-r----- root shadow | 640 | No hacía falta |
| /etc/group | -rw-r--r-- root root | 644 | No hacía falta |
| /etc/gshadow | -rw-r----- root shadow | 640 | No hacía falta |
| /etc/sudoers | -r--r----- root root | 440 | No hacía falta |

Fuera de las carpetas temporales, como `/tmp`, no hay ficheros ni carpetas escribibles por cualquiera. Guardé la lista de los 15 programas SUID como línea base ([informes/suid-base.txt](informes/suid-base.txt)): si aparece uno nuevo, algo va mal. Entre ellos están los dos sudo, sudo-rs (`/usr/lib/cargo/bin/sudo`, el que se usa) y el clásico (`/usr/bin/sudo.ws`), ambos con SUID de root.

![umask 0007 y permisos de los ficheros nuevos](evidencias/paso04-umask.png)

### 5. Cortafuegos y fail2ban

ufw rechaza todo lo que entra salvo SSH en el 2244/tcp. fail2ban vigila el registro de SSH (el journal) y, con 3 fallos en 10 minutos, bloquea la IP durante una hora con una regla de ufw.

```ini
[DEFAULT]
bantime  = 1h
findtime = 10m
maxretry = 3
banaction = ufw

[sshd]
enabled = true
port    = 2244
```

Prueba de fuerza bruta: intenté entrar tres veces por SSH con un usuario que no existe, `intruso`. fail2ban contó los tres fallos y bloqueó la IP de origen con una regla `REJECT` en la primera posición de ufw, por encima de la regla que permite el 2244. Durante el bloqueo tampoco podía entrar yo con mi clave, porque con NAT todo el tráfico llega desde la misma IP (`10.0.2.2`). Se desbloquea con `sudo fail2ban-client set sshd unbanip 10.0.2.2`.

![Cortafuegos activo: solo el 2244 permitido](evidencias/paso05-ufw.png)

![Detección en directo de los intentos con un usuario inexistente](evidencias/paso05-deteccion.png)

![fail2ban bloquea 10.0.2.2](evidencias/paso05-baneado.png)

![La regla de bloqueo en la posición 1 de ufw](evidencias/paso05-regla-ufw.png)

### 6. /tmp y /dev/shm sin ejecución

Son carpetas donde cualquier usuario puede escribir, y el malware las usa para descargar y lanzar sus programas. En Ubuntu 26.04.1, `/tmp` ya viene montado en la RAM (`tmpfs`) con `nosuid` y `nodev`, pero sin `noexec`.

- `/tmp`: un drop-in de systemd, `/etc/systemd/system/tmp.mount.d/override.conf`, que añade `noexec` y limita el tamaño a 512 MB (por defecto, la mitad de la RAM):

```ini
[Mount]
Options=mode=1777,strictatime,nosuid,nodev,noexec,size=512M,nr_inodes=1m,x-systemd.graceful-option=usrquota
```

- `/dev/shm`: una línea en `/etc/fstab`, revisada con `findmnt --verify` antes de reiniciar:

```text
tmpfs  /dev/shm  tmpfs  defaults,nosuid,nodev,noexec  0  0
```

Cómo lo comprobé: `findmnt` muestra `noexec` en los dos montajes. Un programa copiado a `/tmp` da `Permission denied`, aunque tenga permiso de ejecución. Pero `bash /tmp/s.sh` sí funciona, porque se ejecuta bash, que está en `/usr/bin`, y solo lee el fichero: `noexec` frena al malware sencillo, no a quien conoce el truco. Por eso es una capa más, no una solución completa.

![noexec bloquea la ejecución, pero bash puede leer el script](evidencias/paso06-noexec.png)

### 7. Auditoría y actualizaciones

auditd vigila estos ficheros, agrupados por etiqueta:
- `identidad`: /etc/passwd, /etc/shadow, /etc/group y /etc/gshadow
- `sudoers`: /etc/sudoers y /etc/sudoers.d/
- `ssh`: /etc/ssh/sshd_config y /etc/ssh/sshd_config.d/

Solo registra escritura y cambios de atributos (`-p wa`). Leer /etc/passwd es algo
que hace el sistema cientos de veces por minuto, y registrarlo llenaría el log de ruido.

El `auid` es el usuario que inició la sesión, y no cambia aunque use sudo:
el registro dice quién fue de verdad, no solo "root".

Cómo lo comprobé: creé y borré un usuario de prueba, y `ausearch -k identidad -i`
muestra `auid=jsanchez`, `uid=root` y `comm=useradd`.

![auditd registra quién creó el usuario aunque usara sudo](evidencias/paso07-ausearch.png)

Actualizaciones: unattended-upgrades ya venía activo en Ubuntu Server 26.04.1
(`20auto-upgrades` con los dos valores a "1"). Instala cada día solo los parches
del repositorio -security. No reinicia solo: hay que revisar /run/reboot-required.

### 8. Automatización con hardening.sh

`hardening.sh` aplica los pasos 3 a 7 de una vez sobre un Ubuntu recién instalado.
Tiene tres zonas: preparación (`set -euo pipefail`, variables y las funciones
`log`, `copia` y `fijar`), comprobaciones (para sin tocar nada si no se ejecuta
como root, si el usuario no existe o si no tiene clave pública, para no dejarme
fuera) y trabajo (bloques 1 a 7, en el orden de la guía).

Es idempotente: se puede ejecutar varias veces sin duplicar nada. Los ficheros
completos se reescriben con heredocs, y las líneas sueltas se cambian si existen
o se añaden si no (función `fijar`). Lo comprobé ejecutándolo dos veces seguidas
y contando las líneas con `grep -c`.

Lo escribí por etapas pasando `bash -n` y ShellCheck en cada una.

![Segunda ejecución sin duplicados](evidencias/paso08-idempotente.png)

### 9. Medición final

Para probar el script de verdad, restauré la instantánea `limpia` (un Ubuntu
recién instalado, sin endurecer), instalé mi clave pública y ejecuté solo
`hardening.sh`. Tras reiniciar, SSH respondía únicamente por el 2244, y el 22
ya no contestaba.

Lynis pasó de 58 a 68, con la misma versión (3.1.6) en las dos mediciones.
Quedaba un aviso, PKGS-7392: un parche de seguridad del `sudo` clásico
(sudo.ws, que la 26.04.1 mantiene instalado junto a sudo-rs), publicado después
de ejecutar el script. Lancé unattended-upgrades a mano, lo instaló, comprobé
que el sudo activo seguía siendo sudo-rs, y al volver a medir Lynis dio
0 avisos y un índice de 73.

![Lynis después del script: 68](evidencias/paso09-lynis-despues.png)
![El puerto 22 ya no responde](evidencias/paso09-puerto22-cerrado.png)
![unattended-upgrades instala el parche de sudo](evidencias/paso09-unattended-sudo.png)
![Tras el parche: 0 avisos y 73](evidencias/paso09-sin-warnings.png)

### 10. Principios de zero trust

| Regla | Cómo la aplico |
| --- | --- |
| Nunca confíes, verifica siempre | SSH solo con clave; `sudo` pide la contraseña en cada uso; la hora llega autenticada con NTS |
| Mínimo privilegio | root bloqueado, `AllowUsers`, umask 027 y solo el puerto 2244 abierto |
| Asume que ya te han entrado | `/tmp` sin ejecución, auditd, registro de `sudo` y sesiones que caducan a los 15 minutos |

Aplico principios de zero trust, no una arquitectura zero trust completa.
El tráfico de salida sigue abierto a propósito: lo cerraré al montar Wazuh.

`hardening.sh` incluye estas medidas en el bloque 8. Las añadí después de la
medición del paso 9, así que el 68 de Lynis corresponde a la versión anterior.

![sudo pide la contraseña siempre y lo registra](evidencias/paso10-sudo-log.png)
![La sesión caduca y no se puede desactivar](evidencias/paso10-tmout.png)
![La hora, autenticada con NTS](evidencias/paso10-hora-nts.png)
![El script aplica el bloque 8](evidencias/paso10-script.png)

## Decisiones y contrapartidas

Ver [decisiones.md](decisiones.md).

## Gobierno, riesgo y cumplimiento

Sistema de categoría BÁSICA según el ENS. Riesgos, relación con las normas
(ENS e ISO 27001) y brechas en [grc.md](grc.md). Mapeo orientativo, no auditado.

## Lo que aprendí

- Que un script termine con `0` no basta: hay que leer toda la salida.
- Un script se prueba en una máquina limpia, no en la que ya está arreglada.
- Hay que volver a medir después de cada arreglo: puede salir un parche nuevo justo después.
- Los ficheros de `sudo` se comprueban antes de aplicarlos, porque un error te deja sin administrador.
- Lo que se descarga se verifica siempre, aunque sea de mi propio repositorio.

## Próximos pasos

- Montar Wazuh en otra VM: alertas, integridad de ficheros y registros fuera del servidor.
- Escanear el servidor con nmap desde esa VM y cerrar el tráfico de salida.
- Aplicar las mejoras de SSH que sugiere Lynis (SSH-7408) y los avisos legales (BANN-7126 y BANN-7130).
- Montar /var/tmp sin ejecución y hacer copias de seguridad.
