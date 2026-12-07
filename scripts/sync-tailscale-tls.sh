#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "Please run with sudo: sudo bash ~/sync-tailscale-tls.sh [--install-timer]" >&2
  exit 1
fi

DOMAIN="${TAILSCALE_DOMAIN:-robino-hp-elitedesk800.tailfbeb87.ts.net}"
CERT_DIR="/var/lib/homelab-tailscale-tls"
CERT_FILE="${CERT_DIR}/${DOMAIN}.crt"
KEY_FILE="${CERT_DIR}/${DOMAIN}.key"
KUBECONFIG="/etc/rancher/k3s/k3s.yaml"
export KUBECONFIG

install -d -m 700 "${CERT_DIR}"

echo "==> Requesting/renewing Tailscale Let's Encrypt certificate for ${DOMAIN}..."
if ! tailscale cert --cert-file "${CERT_FILE}" --key-file "${KEY_FILE}" "${DOMAIN}"; then
  echo "" >&2
  echo "ERROR: tailscale cert failed. Make sure HTTPS Certificates are enabled in:" >&2
  echo "  https://login.tailscale.com/admin/dns" >&2
  exit 1
fi

echo "==> Updating Kubernetes TLS secret kube-system/tailscale-tls..."
/usr/local/bin/kubectl -n kube-system create secret tls tailscale-tls \
  --cert="${CERT_FILE}" \
  --key="${KEY_FILE}" \
  --dry-run=client -o yaml | /usr/local/bin/kubectl apply -f -

echo "==> Configuring Traefik default TLSStore in kube-system..."
cat <<'EOF' | /usr/local/bin/kubectl apply -f -
apiVersion: traefik.io/v1alpha1
kind: TLSStore
metadata:
  name: default
  namespace: kube-system
spec:
  defaultCertificate:
    secretName: tailscale-tls
EOF

if [[ "${1:-}" == "--install-timer" ]]; then
  echo "==> Installing monthly systemd renewal timer..."
  install -m 755 "$0" /usr/local/sbin/sync-tailscale-tls.sh
  cat <<'EOF' > /etc/systemd/system/homelab-tailscale-tls.service
[Unit]
Description=Renew Tailscale Let's Encrypt cert and sync to K3s Traefik TLSStore
After=network-online.target tailscaled.service k3s.service
Wants=network-online.target

[Service]
Type=oneshot
ExecStart=/usr/local/sbin/sync-tailscale-tls.sh
EOF

  cat <<'EOF' > /etc/systemd/system/homelab-tailscale-tls.timer
[Unit]
Description=Monthly renewal of Tailscale TLS cert for K3s Traefik

[Timer]
OnCalendar=monthly
RandomizedDelaySec=1h
Persistent=true

[Install]
WantedBy=timers.target
EOF

  systemctl daemon-reload
  systemctl enable --now homelab-tailscale-tls.timer
  echo "==> Systemd timer enabled: homelab-tailscale-tls.timer"
fi

echo "==> Done! Trusted HTTPS is now active for https://${DOMAIN}"
