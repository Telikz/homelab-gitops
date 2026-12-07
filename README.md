# homelab-gitops

GitOps repository for the `robino-hp-elitedesk800` K3s homelab cluster, managed by **ArgoCD** using the App-of-Apps pattern.

## Structure

- `bootstrap/root-app.yaml` — Root ArgoCD `Application` watching `apps/`.
- `apps/` — ArgoCD `Application` manifests (add a new file here to deploy a new app automatically).
- `infrastructure/` — Cluster-wide networking/platform manifests (ArgoCD ingress, etc.).
- `workloads/` — Application manifests (starting with [Homepage](https://gethomepage.dev/)).
- `scripts/sync-tailscale-tls.sh` — Fetches/renews the Tailscale Let's Encrypt cert for `robino-hp-elitedesk800.tailfbeb87.ts.net` and loads it into Traefik's default `TLSStore`.

## URLs

- **Homepage**: `https://robino-hp-elitedesk800.tailfbeb87.ts.net/` (HTTP also available on `http://homepage.100.93.104.119.sslip.io`)
- **ArgoCD**: `https://robino-hp-elitedesk800.tailfbeb87.ts.net/argocd` (HTTP also available on `http://argocd.100.93.104.119.sslip.io/argocd`)

## Enabling Trusted Tailscale HTTPS

1. Enable HTTPS certificates in the Tailscale Admin Console: <https://login.tailscale.com/admin/dns> (**Enable HTTPS**).
2. Run the TLS sync script on `homelab`:
   ```bash
   ssh -t homelab 'sudo bash ~/sync-tailscale-tls.sh --install-timer'
   ```
   This fetches a trusted Let's Encrypt certificate via `tailscale cert`, saves it as `kube-system/tailscale-tls`, sets Traefik's default `TLSStore`, and installs a monthly systemd renewal timer.

## Adding a New App

1. Add manifests under `workloads/<app-name>/` with a `kustomization.yaml`.
2. Add an ArgoCD `Application` under `apps/<app-name>.yaml`.
3. Commit and push to `main` — ArgoCD will auto-sync within ~3 minutes (or click **Refresh** in the UI).
