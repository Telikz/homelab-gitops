#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Please run with sudo: sudo bash ~/harden-ufw.sh" >&2
  exit 1
fi

LAN_CIDR="${LAN_CIDR:-192.168.10.0/24}"

echo "==> Adding scoped UFW rules (Tailscale + LAN ${LAN_CIDR} only)..."
# Add safe scoped rules FIRST before removing any broad rules
for port in 22 80 443 6443; do
  ufw allow in on tailscale0 to any port "${port}" proto tcp comment "Homelab port ${port} (Tailscale)"
  ufw allow from "${LAN_CIDR}" to any port "${port}" proto tcp comment "Homelab port ${port} (LAN)"
done

# Ensure K3s pod/service CIDR rules stay in place
ufw allow from 10.42.0.0/16 to any comment "K3s pod CIDR"
ufw allow from 10.43.0.0/16 to any comment "K3s service CIDR"
ufw route allow from 10.42.0.0/16 to any comment "K3s pod forward out"
ufw route allow to 10.42.0.0/16 comment "K3s pod forward in"
ufw route allow from 10.43.0.0/16 to any comment "K3s service forward out"
ufw route allow to 10.43.0.0/16 comment "K3s service forward in"

echo "==> Removing broad 'Anywhere' rules for ports 22, 80, 443, 6443..."
for rule in "6443/tcp" "80/tcp" "443/tcp" "22/tcp" "22" "OpenSSH"; do
  ufw --force delete allow "${rule}" 2>/dev/null || true
done

echo "==> Current UFW status:"
ufw status numbered
