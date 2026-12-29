# GRC: vps-hardening-lab

Revisado: diciembre de 2026 · Próxima revisión: junio de 2027
Mapeo orientativo, no auditado.

## 1. Categoría según el ENS y gobierno

| Dimensión | Pregunta | Nivel | Por qué |
| --- | --- | --- | --- |
| Confidencialidad | ¿Y si alguien lee lo que no debe? | Bajo | No hay datos reales ni personales |
| Integridad | ¿Y si alguien lo modifica? | Bajo | Se reconstruye con hardening.sh |
| Trazabilidad | ¿Hace falta saber quién hizo qué? | Bajo | Nadie más lo usa |
| Autenticidad | ¿Hace falta garantizar quién es quién? | Bajo | Un único usuario de laboratorio |
| Disponibilidad | ¿Y si deja de funcionar? | Bajo | Nadie depende de él |

**Categoría: BÁSICA.** Aplico alguna medida que el ENS solo pide a partir del
nivel medio, como el cierre de sesiones inactivas (mp.eq.2). Es voluntario.

**Gobierno:** soy a la vez responsable del sistema y de la seguridad.
El ENS pide que sean personas distintas. Lo compenso registrando los cambios
críticos y el uso de sudo, y documentando cada cambio en Git.

## 2. Riesgos principales

Activos: el servidor, mi clave privada SSH, los registros y hardening.sh.

| Amenaza | Sin medidas | Medidas (paso) | Con medidas | Tratamiento |
| --- | --- | --- | --- | --- |
| Fuerza bruta contra SSH | Alto | Solo claves, fail2ban, puerto 2244 (3, 5) | Medio | Mitigar |
| Robo de la clave privada | Alto | Clave con passphrase (3) | Medio | Mitigar |
| Malware lanzado desde /tmp | Medio | noexec en /tmp y /dev/shm (6) | Bajo | Mitigar |
| Vulnerabilidad sin parchear | Alto | Actualizaciones automáticas (7) | Medio | Mitigar y vigilar |
| Error o abuso del administrador | Alto | sudo pide siempre y queda registrado (7, 10) | Alto | Aceptar y documentar |
| Pérdida de la configuración | Alto | hardening.sh en GitHub (8) | Medio | Mitigar en parte |

## 3. Cumplimiento

| Medida | Paso | ENS (Anexo II) | ISO 27001:2022 | Evidencia |
| --- | --- | --- | --- | --- |
| Comprobar el hash de la ISO | 1 | op.pl.3 | 5.21 | [captura](evidencias/paso01-hash-true.png) |
| Comprobar la huella del servidor | 1 | mp.com.3 | 8.20 | [captura](evidencias/paso01-huellas.png) |
| Lynis antes y después | 2, 9 | op.mon.3 | 8.8 | [captura](evidencias/paso09-lynis-despues.png) |
| SSH solo con clave, sin root | 3 | op.acc.1, op.acc.6 | 8.5 | [captura](evidencias/paso03-password-denegada.png) |
| Contraseñas robustas y caducidad | 3 | op.acc.6 | 5.17 | [captura](evidencias/paso03-pwquality.png) |
| umask 027 y línea base de SUID | 4 | op.acc.4, op.exp.3 | 8.3, 8.18 | [captura](evidencias/paso04-umask.png) |
| Cortafuegos de entrada | 5 | mp.com.1 | 8.20 | [captura](evidencias/paso05-ufw.png) |
| fail2ban | 5 | op.mon.1 | 8.16 | [captura](evidencias/paso05-baneado.png) |
| /tmp y /dev/shm sin ejecución | 6 | op.exp.6 (parcial) | 8.7 | [captura](evidencias/paso06-noexec.png) |
| auditd sobre ficheros críticos | 7 | op.exp.8 | 8.15 | [captura](evidencias/paso07-ausearch.png) |
| Actualizaciones automáticas | 7 | op.exp.4 | 8.8 | [captura](evidencias/paso09-unattended-sudo.png) |
| hardening.sh y Git | 8 | op.exp.3 | 8.9, 8.32 | [captura](evidencias/paso08-idempotente.png) |
| sudo sin caché y registrado | 10 | op.acc.6, op.exp.8 | 8.2 | [captura](evidencias/paso10-sudo-log.png) |
| Sesiones que caducan | 10 | mp.eq.2 | 8.5 | [captura](evidencias/paso10-tmout.png) |
| Hora autenticada con NTS | 10 | op.exp.8 | 8.17 | [captura](evidencias/paso10-hora-nts.png) |

La directiva europea NIS2 queda solo como referencia: a diciembre de 2026
España no la ha transpuesto.

## 4. Brechas y plan

- **Sin copias de seguridad:** las instantáneas no lo son. Plan: copiar /etc y los registros a otra máquina.
- **Registros solo en el propio servidor:** un intruso con root puede borrarlos. Plan: enviarlos a Wazuh.
- **Salida a internet abierta:** aplazada a propósito. Plan: cerrarla al instalar el agente de Wazuh.
- **Sin antivirus ni alertas centralizadas.** Plan: Wazuh.
- **SSH sin doble factor.** Justificado en decisiones.md. En un servidor real, activarlo.
- **/var/tmp permite ejecutar programas.** Plan: montarlo con noexec.
- **/var/log en la misma partición que /.** Aceptado en el laboratorio.
- **Un único administrador y disco sin cifrar.** Aceptado: no hay datos reales.
- **Normativa:** revisar en 2027 si España transpone NIS2.
