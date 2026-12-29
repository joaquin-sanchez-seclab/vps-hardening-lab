#!/bin/bash
# hardening.sh: endurece un Ubuntu Server 26.04.1 recién instalado.
# Uso: sudo ./hardening.sh <usuario_admin>

set -euo pipefail

USUARIO="${1:?Uso: sudo $0 <usuario_admin>}"
PUERTO_SSH=2244
FECHA=$(date +%Y%m%d-%H%M%S)

log()   { echo "[hardening] $*"; }
copia() { if [[ -f "$1" ]]; then cp -a "$1" "$1.bak-$FECHA"; fi; }
fijar() {  # fijar CLAVE VALOR FICHERO: deja la línea "CLAVE VALOR" una sola vez
  if grep -qE "^$1[[:space:]]" "$3"; then
    sed -i -E "s|^$1[[:space:]].*|$1\t$2|" "$3"
  else
    printf '%s\t%s\n' "$1" "$2" >> "$3"
  fi
}

# --- 0. Comprobaciones: mejor no hacer nada que dejarte fuera ---
if [[ $EUID -ne 0 ]]; then
  echo "Ejecuta el script con sudo." >&2
  exit 1
fi
if ! id "$USUARIO" &>/dev/null; then
  echo "El usuario $USUARIO no existe." >&2
  exit 1
fi
if [[ ! -s "/home/$USUARIO/.ssh/authorized_keys" ]]; then
  echo "$USUARIO no tiene clave pública: sin ella te quedarías fuera." >&2
  exit 1
fi

# --- 1. Paquetes (pasos 2 a 7) ---
log "Actualizando e instalando paquetes"
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get full-upgrade -y -q
apt-get install -y -q lynis libpam-pwquality ufw fail2ban auditd unattended-upgrades

# --- 2. SSH (paso 3) ---
log "Configurando SSH en el puerto $PUERTO_SSH"
cat > /etc/ssh/sshd_config.d/01-hardening.conf <<EOF
Port $PUERTO_SSH
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
PubkeyAuthentication yes
MaxAuthTries 3
LoginGraceTime 30
X11Forwarding no
AllowUsers $USUARIO
EOF
mkdir -p /run/sshd
sshd -t
systemctl daemon-reload
systemctl restart ssh.socket
systemctl restart ssh.service

# --- 3. Contraseñas (paso 3) ---
log "Política de contraseñas"
copia /etc/security/pwquality.conf
sed -i -E 's/^#? *minlen *=.*/minlen = 12/' /etc/security/pwquality.conf
sed -i -E 's/^#? *maxrepeat *=.*/maxrepeat = 3/' /etc/security/pwquality.conf
if [[ "$(passwd -S "$USUARIO" | awk '{print $2}')" == "P" ]]; then
  chage -m 1 -M 90 -W 14 "$USUARIO"
else
  log "$USUARIO no tiene contraseña: no se aplica caducidad"
fi

# --- 4. umask y permisos (paso 4) ---
log "umask, homes y valores por defecto"
copia /etc/login.defs
fijar UMASK 027 /etc/login.defs
fijar HOME_MODE 0750 /etc/login.defs
fijar PASS_MAX_DAYS 90 /etc/login.defs
fijar PASS_MIN_DAYS 1 /etc/login.defs
fijar PASS_WARN_AGE 14 /etc/login.defs
chmod 750 "/home/$USUARIO"
find / -xdev -type f -perm -4000 2>/dev/null | sort > /root/suid-base.txt || true

# --- 5. Cortafuegos y fail2ban (paso 5) ---
log "ufw y fail2ban"
ufw default deny incoming
ufw default allow outgoing
ufw allow "$PUERTO_SSH"/tcp comment 'SSH'
ufw --force enable
cat > /etc/fail2ban/jail.local <<EOF
[DEFAULT]
bantime  = 1h
findtime = 10m
maxretry = 3
banaction = ufw

[sshd]
enabled = true
port    = $PUERTO_SSH
EOF
systemctl enable fail2ban
systemctl restart fail2ban

# --- 6. /tmp y /dev/shm (paso 6) ---
log "Montajes de /tmp y /dev/shm"
install -d -m 755 /etc/systemd/system/tmp.mount.d
cat > /etc/systemd/system/tmp.mount.d/override.conf <<'EOF'
[Mount]
Options=mode=1777,strictatime,nosuid,nodev,noexec,size=512M,nr_inodes=1m,x-systemd.graceful-option=usrquota
EOF
chmod 644 /etc/systemd/system/tmp.mount.d/override.conf
copia /etc/fstab
if ! grep -qE '^tmpfs[[:space:]]+/dev/shm[[:space:]]' /etc/fstab; then
  echo 'tmpfs  /dev/shm  tmpfs  defaults,nosuid,nodev,noexec  0  0' >> /etc/fstab
fi
systemctl daemon-reload
findmnt --verify || log "AVISO: revisa /etc/fstab antes de reiniciar"

# --- 7. auditd y actualizaciones (paso 7) ---
log "auditd y actualizaciones automáticas"
cat > /etc/audit/rules.d/hardening.rules <<'EOF'
-w /etc/passwd -p wa -k identidad
-w /etc/shadow -p wa -k identidad
-w /etc/group -p wa -k identidad
-w /etc/gshadow -p wa -k identidad
-w /etc/sudoers -p wa -k sudoers
-w /etc/sudoers.d/ -p wa -k sudoers
-w /etc/ssh/sshd_config -p wa -k ssh
-w /etc/ssh/sshd_config.d/ -p wa -k ssh
EOF
augenrules --load
cat > /etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF

# --- 8. Zero trust (paso 10) ---
log "sudo y sesiones"
tmp=$(mktemp)
cat > "$tmp" <<'EOF'
Defaults timestamp_timeout=0
Defaults use_pty
EOF
visudo -c -f "$tmp"
install -m 440 -o root -g root "$tmp" /etc/sudoers.d/zero-trust
rm -f "$tmp"
cat > /etc/profile.d/tmout.sh <<'EOF'
TMOUT=900
readonly TMOUT
export TMOUT
EOF
chmod 644 /etc/profile.d/tmout.sh

log "Terminado. Reinicia con: sudo reboot"
log "Después, entra por el puerto $PUERTO_SSH (en el laboratorio: ssh -p 2223 $USUARIO@127.0.0.1)"
