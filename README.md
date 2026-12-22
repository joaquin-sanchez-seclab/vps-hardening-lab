# vps-hardening-lab

Endurecimiento de un Ubuntu Server 26.04 tipo VPS, automatizado con Bash y cloud-init, con principios de zero trust y un mapeo orientativo al ENS, ISO/IEC 27001 y NIS2.

## Resultado

| Medida | Antes | Después |
| --- | --- | --- |
| Hardening index de Lynis | (paso 2) | (paso 9) |
| Sugerencias de Lynis | (paso 2) | (paso 9) |
| Entrar por SSH con contraseña | Permitido | Rechazado |
| Puertos abiertos | 22 | 2244, con cortafuegos y fail2ban |

## Entorno del laboratorio

| Componente | Versión |
| --- | --- |
| Anfitrión | Windows 11 Pro 26H2 (compilación 26300.10251) |
| VirtualBox | 7.2.20 r175154 |
| Ubuntu Server | 26.04.x LTS, ISO verificada con SHA256 |
| Cliente SSH | OpenSSH_for_Windows 9.5p2, LibreSSL 3.8.2 |

## Cómo reproducirlo

1. Instala Ubuntu Server 26.04 en una máquina nueva.
2. Copia tu clave pública a ~/.ssh/authorized_keys.
3. Ejecuta: sudo ./hardening.sh tu_usuario
4. Reinicia y entra por el puerto 2244.

## Qué hace, paso a paso

### 1. Instalación verificada
Qué hice. Por qué. Cómo lo comprobé.
![Huellas del servidor](evidencias/paso01-huellas.png)

### 2. Medición inicial con Lynis
### 3. SSH solo con clave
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