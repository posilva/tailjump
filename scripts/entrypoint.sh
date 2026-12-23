#!/bin/sh
set -eu
mkdir -p /home/tailjump/.ssh /etc/ssh/host-keys /run/sshd
chown tailjump:tailjump /home/tailjump /home/tailjump/.ssh
chmod 700 /home/tailjump/.ssh
for type in ed25519 rsa; do
  key="/etc/ssh/host-keys/ssh_host_${type}_key"
  [ -f "$key" ] || ssh-keygen -q -t "$type" -N '' -f "$key"
done
# Authorized keys are managed separately from the persistent client configuration.
mkdir -p /etc/ssh/authorized_keys
if [ -f /tailjump-config/authorized_keys ]; then
  cp /tailjump-config/authorized_keys /etc/ssh/authorized_keys/tailjump
  chmod 644 /etc/ssh/authorized_keys/tailjump
else
  rm -f /etc/ssh/authorized_keys/tailjump
fi
if [ -f /tailjump-config/resolv.conf ]; then
  cat /tailjump-config/resolv.conf > /etc/resolv.conf
fi
/usr/sbin/sshd -D -e -o HostKey=/etc/ssh/host-keys/ssh_host_ed25519_key -o HostKey=/etc/ssh/host-keys/ssh_host_rsa_key -o AuthorizedKeysFile=/etc/ssh/authorized_keys/%u -o PrintMotd=no -o PermitRootLogin=no -o PasswordAuthentication=no -o PermitEmptyPasswords=no -o KbdInteractiveAuthentication=no -o AllowAgentForwarding=yes -o AllowUsers=tailjump &
sshd_pid=$!
/usr/local/bin/containerboot &
tailscale_pid=$!
stop() {
  kill "$sshd_pid" "$tailscale_pid" 2>/dev/null || true
  wait "$sshd_pid" "$tailscale_pid" 2>/dev/null || true
}
trap 'stop; exit 0' TERM INT
while kill -0 "$sshd_pid" 2>/dev/null && kill -0 "$tailscale_pid" 2>/dev/null; do
  sleep 2 &
  wait "$!" || true
done
stop
exit 1
