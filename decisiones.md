# Decisiones de seguridad

## Cuenta nominal en lugar de genérica (paso 1)
- Qué: usuario personal jsanchez, solo en el grupo sudo; borrado el usuario del instalador.
- Riesgo que mitiga: acciones sin dueño claro en los registros, y grupos con privilegios innecesarios.
- Cómo se comprueba: groups jsanchez → jsanchez : jsanchez sudo
- Contrapartida: ninguna. En un equipo con varios administradores, una cuenta por persona.

## Sin audio, USB ni disquete en la VM (paso 1)
- Qué: dispositivos desactivados en la configuración de VirtualBox; ratón PS/2 para poder quitar el USB.
- Riesgo que mitiga: menos código del hipervisor expuesto a la VM (mínima funcionalidad).
- Cómo se comprueba: en los Detalles de VirtualBox, Audio y USB salen Inhabilitado.
- Contrapartida: ninguna; un servidor no los usa.

## Contraseñas fuera de SSH (paso 3)
- Qué: PasswordAuthentication no y KbdInteractiveAuthentication no en /etc/ssh/sshd_config.d/01-hardening.conf
- Riesgo que mitiga: fuerza bruta y contraseñas robadas o reutilizadas.
- Cómo se comprueba: ssh -p 2223 -o PubkeyAuthentication=no jsanchez@127.0.0.1 → Permission denied (publickey)
- Contrapartida: si pierdo la clave privada, solo puedo entrar por la consola. Guardo su passphrase en el gestor de contraseñas.

## SSH en el puerto 2244 (paso 3)
- Qué: Port 2244 en /etc/ssh/sshd_config.d/01-hardening.conf
- Riesgo que mitiga: el ruido de los robots que prueban el puerto 22. No frena a quien escanea todos los puertos.
- Cómo se comprueba: sudo ss -tlnp muestra el 2244 escuchando y no el 22.
- Contrapartida: hay que indicar el puerto al conectar, y no sustituye a las claves.

## Caducidad de contraseñas a 90 días (paso 3)
- Qué: chage -m 1 -M 90 -W 14 jsanchez
- Riesgo que mitiga: que una contraseña robada siga sirviendo para siempre.
- Cómo se comprueba: sudo chage -l jsanchez → Password expires: Mar 23, 2027
- Contrapartida: el NIST desaconseja obligar a cambiarlas periódicamente sin indicios de robo, porque la gente pone variantes predecibles (Verano2026!, Otoño2026!). Lo mantengo porque genero cada contraseña nueva con el gestor, que la hace aleatoria, y así evito ese problema.

## Longitud mínima sin complejidad obligatoria (paso 3)
- Qué: minlen = 12 y maxrepeat = 3 en /etc/security/pwquality.conf; dcredit, ucredit, lcredit y ocredit en 0.
- Riesgo que mitiga: contraseñas cortas y fáciles de adivinar.
- Cómo se comprueba: passwd rechaza abc123 con "shorter than 12 characters".
- Contrapartida: no obligo a usar símbolos ni mayúsculas. El NIST recomienda longitud antes que complejidad, porque esas reglas llevan a contraseñas como Password1!.

## umask 027 para todo el sistema (paso 4)
- Qué: UMASK 027 añadida a /etc/login.defs (la 26.04 no la trae); la aplica pam_umask.
- Riesgo que mitiga: que cualquier usuario del sistema pueda leer los ficheros nuevos de otro.
- Cómo se comprueba: umask en una sesión nueva → 0007; un fichero nuevo sale -rw-rw----.
- Contrapartida: si alguna vez hay que compartir ficheros entre usuarios, habrá que dar los permisos a mano con chmod o con un grupo común.


## Sin ignoreip en el laboratorio (paso 5)
- Qué: no uso ignoreip en /etc/fail2ban/jail.local.
- Por qué no lo aplico: con NAT, todo mi tráfico llega desde 10.0.2.2; excluir esa IP anularía la prueba de fuerza bruta.
- En un servidor real: ignoreip = 127.0.0.1/8 ::1 y la IP fija desde la que administro, para no bloquearme a mí mismo.
- Contrapartida: en el laboratorio, un bloqueo me deja fuera también a mí; salgo por la consola de VirtualBox.

## Cortafuegos con política deny incoming (paso 5)
- Qué: ufw default deny incoming, allow outgoing, y solo 2244/tcp permitido.
- Riesgo que mitiga: que cualquier servicio que se instale o se abra por error quede expuesto.
- Cómo se comprueba: sudo ufw status verbose → deny (incoming) y solo las reglas del 2244.
- Contrapartida: cada servicio nuevo necesita su regla. La salida sigue abierta; la cierro en el paso 10.

## /tmp en RAM de 512 MB y sin ejecución (paso 6)
- Qué: drop-in de tmp.mount con noexec y size=512M; /dev/shm con noexec en /etc/fstab.
- Riesgo que mitiga: malware que se descarga y se ejecuta desde carpetas escribibles por todos; llenar la RAM escribiendo en /tmp.
- Cómo se comprueba: findmnt /tmp y findmnt /dev/shm muestran noexec; df -h /tmp → 512M.
- Contrapartida: no impide bash /tmp/script.sh. /tmp se vacía al reiniciar, y algún instalador que ejecute desde /tmp puede fallar: se arregla con sudo mount -o remount,exec /tmp mientras dura la instalación.

## Solo parches de seguridad automáticos (paso 7)
- Qué: unattended-upgrades instala cada día solo lo del repositorio -security; el resto lo actualizo a mano
- Riesgo que mitiga: vulnerabilidades conocidas sin parchear
- Cómo se comprueba: 20auto-upgrades con los dos valores a "1"; el dry-run bloquea resolute-updates (pin -32768)
- Contrapartida: las mejoras que no son de seguridad no llegan solas, y el servidor no reinicia solo aunque un parche del núcleo lo necesite
- Sintaxis: -w: «uso la sintaxis clásica por legibilidad, aunque la moderna (-a always,exit -F path=) es más eficiente».

## [FILE-6310] /var y /home en particiones propias (no aplicada)
- Qué: separar /var y /home en particiones o volúmenes LVM propios.
- Riesgo que mitiga: que /var (con los registros) o /home se llenen y paren todo el sistema, o que un atacante llene el disco para que dejen de guardarse registros.
- Por qué no lo aplico: exige reparticionar, es decir, reinstalar o mover datos con la máquina parada. En la instalación dejé todo el LVM en /. En el laboratorio el riesgo es bajo, y /tmp ya está separado y limitado a 512 MB.
- En un servidor real: decidirlo al instalar, con volúmenes LVM propios para /var, /var/log y /home.

## [BOOT-5122] Contraseña en GRUB (no aplicada)
- Qué: proteger con contraseña el menú de arranque.
- Riesgo que mitiga: que alguien con acceso a la consola arranque en modo de recuperación y entre como root sin contraseña.
- Por qué no lo aplico: en un VPS, la consola solo la tiene el proveedor, y quien entrara en mi cuenta de su panel. En el laboratorio, quien tiene la consola de VirtualBox ya controla el PC entero. Además, complica arreglar un fallo de arranque.
- En un servidor real: sí en máquinas físicas en un CPD compartido o en una oficina, junto con contraseña en la BIOS/UEFI.

## [HRDN-7230] Escáner de malware (aplazada)
- Qué: un escáner que revise el sistema de forma periódica. Lynis propone rkhunter, chkrootkit, OSSEC o Wazuh.
- Riesgo que mitiga: que un programa malicioso o un rootkit pase desapercibido.
- Por qué no lo aplico ahora: lo cubrirá el proyecto de Wazuh, que añade detección de rootkits, integridad de ficheros (también la FINT-4350) y alertas centralizadas. Instalar ahora otra herramienta sería duplicar trabajo.
- Plan: proyecto de Wazuh, con el agente en este servidor.

## NOPASSWD en cloud-init (extra)
- Qué: en user-data.yaml, el usuario se crea sin contraseña (lock_passwd: true) y con sudo NOPASSWD.
- Riesgo que mitiga: tener una contraseña, o su hash, en un fichero público de GitHub; y que alguien la adivine.
- Cómo se comprueba: cloud-init schema da "Valid schema"; el fichero solo lleva la clave pública, el commit y el hash del script.
- Contrapartida: quien robe la clave privada y su passphrase es root sin más barreras. La protección descansa en esa clave.
- Corregido en el paso 10: la caducidad de 90 días podía dejar fuera a un usuario sin contraseña. Ahora hardening.sh solo la aplica si el usuario tiene contraseña (passwd -S).

## sudo sin caché y sesiones de 15 minutos (paso 10)
- Qué: timestamp_timeout=0 en /etc/sudoers.d/zero-trust y TMOUT=900 (readonly) en /etc/profile.d/tmout.sh.
- Riesgo que mitiga: que alguien use una sesión abandonada, o sea root sin escribir la contraseña.
- Cómo se comprueba: dos sudo whoami seguidos piden la contraseña; TMOUT=0 da "readonly variable".
- Contrapartida: es más incómodo. TMOUT no cuenta mientras hay un programa abierto, como nano. En el servidor de cloud-init, sudo no pide contraseña por el NOPASSWD.

## Salida abierta hasta montar Wazuh (paso 10)
- Qué: ufw deja salir todo el tráfico.
- Riesgo: que un intruso descargue herramientas o saque datos.
- Por qué no lo aplico: el agente de Wazuh necesitará salir por el 1514 y el 1515, y tendría que rehacer las reglas.
- Plan: cerrar la salida en el proyecto de Wazuh.

## Doble factor en SSH (no aplicada)
- Qué: pedir un código del móvil además de la clave.
- Riesgo que mitiga: que roben la clave y su passphrase.
- Por qué no lo aplico: el secreto es de cada usuario y no se puede automatizar en el script. Un error puede dejarme fuera.
- En un servidor real: sí, sobre todo si está expuesto a internet.
La salida sigue abierta; la cerraré al montar Wazuh.
