# Cloudflare Tunnel and NGINX Reverse Proxy Handbook

**Purpose:** Reusable installation, configuration, verification and troubleshooting guide for publishing applications hosted on an Ubuntu server through Cloudflare Tunnel and NGINX.

**Validated project reference:** VAK.life on Kala (Dell PowerEdge T150). Kabali is the local development workstation. Replace project-specific values before reusing this guide.

## 1. Execution labels and placeholders

- **KALA — SERVER:** Ubuntu server, normally reached from Kabali over SSH.
- **KABALI — LOCAL:** Local workstation.
- **CLOUDFLARE DASHBOARD:** Browser-based Cloudflare configuration.

| Placeholder | Meaning | VAK.life example |
|---|---|---|
| `YOUR_DOMAIN` | Production hostname | `vak.life` |
| `YOUR_DEV_DOMAIN` | Development hostname | `dev.vak.life` |
| `YOUR_TUNNEL_NAME` | Human-readable tunnel name | `vak-life-production` |
| `YOUR_TUNNEL_ID` | Tunnel UUID | Keep private where appropriate |
| `YOUR_SERVER_USER` | Ubuntu login user | `vakadmin` |

Never commit tunnel credentials, account certificates, tokens, private keys, passwords or `.env` files.

## 2. Multi-environment architecture and traffic flow

### 2.1 VAK.life production and development architecture

The diagram shows the verified target topology: one Cloudflare Tunnel shared by two hostname routes, NGINX selecting the environment by hostname, and two independent Docker Compose application deployments.

![VAK.life Cloudflare, NGINX, production and development architecture](vak-life-cloudflare-nginx-architecture.png)

**Environment mapping**

| Item | Production | Development |
|---|---|---|
| Git branch | `master` | `dev` |
| Public hostname | `vak.life` | `dev.vak.life` |
| NGINX upstream | `127.0.0.1:3000` | `127.0.0.1:3001` |
| Docker image | `vak-life:local` | `vak-life-dev:local` |
| Compose project | `vak-life-repo` (default directory-derived name) | `vak-life-dev` |
| Container port | `3000` | `3000` |
| Host binding | `0.0.0.0:3000` in current production Compose | `127.0.0.1:3001` |
| Access policy | Public | NGINX Basic Authentication |

The two applications are separate deployments. They have independent source checkouts, containers, Compose project identity, host ports and environment files. They share the Kala host, NGINX service and Cloudflare Tunnel.

**Important:** The current production Compose file binds port 3000 to all host interfaces (`0.0.0.0:3000`). This is a known hardening item for Phase 11.3. The development port is bound to loopback. Do not describe both application ports as private until production binding and firewall exposure are verified and corrected.

### 2.2 Request and response flow

**Request direction**

1. A visitor opens `https://vak.life` or `https://dev.vak.life`.
2. Cloudflare DNS resolves the hostname and Cloudflare's edge receives the HTTPS request.
3. Cloudflare forwards the request through the existing encrypted tunnel `vak-life-production` to the `cloudflared` service on Kala.
4. `cloudflared` forwards the request over local HTTP to NGINX at `127.0.0.1:80`.
5. NGINX inspects the hostname:
   - `vak.life` / `www.vak.life` → production upstream `127.0.0.1:3000`.
   - `dev.vak.life` → development upstream `127.0.0.1:3001`, protected by Basic Authentication.
6. The selected Next.js container processes the request.

**Response direction**

1. The selected Next.js application returns its response to NGINX.
2. NGINX returns the response to `cloudflared` over local HTTP.
3. `cloudflared` sends it through the encrypted tunnel to Cloudflare.
4. Cloudflare returns the response to the visitor over HTTPS.

### 2.3 Protocol and security boundaries

| Connection | Protocol | Security meaning |
|---|---|---|
| Visitor → Cloudflare | HTTPS / TLS | Public browser connection is encrypted and certificate-authenticated. |
| Cloudflare ↔ `cloudflared` on Kala | Encrypted Cloudflare Tunnel | Tunnel transport is encrypted and initiated outbound from Kala. |
| `cloudflared` → NGINX | HTTP to `127.0.0.1:80` | Local loopback connection on Kala. |
| NGINX → production app | HTTP to `127.0.0.1:3000` | Local upstream; current Docker port binding still needs Phase 11.3 hardening. |
| NGINX → development app | HTTP to `127.0.0.1:3001` | Local upstream; development host port is bound to loopback. |

Do not describe the local HTTP hops as HTTPS. Cloudflare Tunnel encryption does not automatically turn the local NGINX and application connections into TLS connections.

### 2.4 Why one tunnel is sufficient

The named tunnel `vak-life-production` can publish multiple hostnames. Its ingress rules match each hostname and forward both to the same local NGINX listener. NGINX then routes to the correct application based on the HTTP `Host` header.

A second tunnel is not required merely to separate production and development applications. Separate tunnels may be considered later if independent tunnel lifecycle, network boundaries or access administration are required.

## 3. Networking and security concepts

### 3.1 DNS — Domain Name System

DNS maps hostnames to network destinations. Hostinger is the domain registrar in this project; Cloudflare is the active DNS provider after the domain's nameservers are delegated to Cloudflare.

- **Hostinger:** nameserver delegation to the nameservers assigned by Cloudflare.
- **Cloudflare Dashboard → DNS → Records:** view and manage zone records.
- **Kala / cloudflared CLI:** `cloudflared tunnel route dns ...` can create a hostname route for a tunnel.

For a locally managed tunnel, the target normally has the form `YOUR_TUNNEL_ID.cfargotunnel.com`. Public DNS queries for proxied hostnames can return Cloudflare edge IP addresses rather than expose the underlying CNAME target. Verify the actual record in Cloudflare DNS.

### 3.2 SSL, TLS and HTTPS

SSL is an obsolete predecessor to TLS. Modern HTTPS uses TLS.

TLS provides encryption, integrity protection and server authentication. A certificate binds a hostname to a public key and participates in the TLS handshake; the certificate itself is not the encryption protocol.

In this architecture, visitors use HTTPS to Cloudflare. Cloudflare Tunnel provides encrypted transport between Cloudflare and `cloudflared`. The local `cloudflared → NGINX` and NGINX → application hops use HTTP over loopback.

**Configuration locations**

- Cloudflare Dashboard → SSL/TLS → Overview: review the zone's SSL/TLS mode.
- Cloudflare Dashboard → SSL/TLS → Edge Certificates: review edge certificate and HTTPS settings.
- NGINX on Kala: configure TLS here only if the origin-side architecture is deliberately changed to use HTTPS.

Do not infer that a Cloudflare SSL/TLS setting encrypts every internal hop.

### 3.3 CDN — Content Delivery Network

A CDN uses distributed edge locations to deliver eligible content closer to visitors and may cache eligible responses. Cloudflare's proxy can provide edge security, acceleration and caching. The Next.js application in this design still runs in Docker on Kala; it is not hosted on Cloudflare.

Configure proxy status in DNS records and caching behaviour under Cloudflare Caching / Cache Rules. Avoid caching authenticated, personalized or dynamic responses unless the application and rules are designed for it.

### 3.4 Quick comparison

| Concept | Purpose | VAK.life configuration |
|---|---|---|
| DNS | Maps hostnames to destinations | Hostinger nameserver delegation; Cloudflare DNS records |
| SSL | Obsolete predecessor to TLS | Not used |
| TLS | Encrypts/authenticates connections and protects integrity | Cloudflare edge; encrypted tunnel transport |
| CDN | Distributes and may cache eligible content | Cloudflare proxy and caching settings |

## 4. Prerequisites

- Ubuntu Server with administrator (`sudo`) access.
- Domain active in Cloudflare.
- Nameserver control at the registrar.
- Application running locally on Kala.
- SSH access from Kabali to Kala.
- Outbound internet access from Kala.

**KABALI — LOCAL:**

```bash
ssh YOUR_SERVER_USER@YOUR_SERVER_IP
```

## 5. NGINX reverse proxy

NGINX accepts requests from `cloudflared` and forwards them to the appropriate local application. For VAK.life, hostname-based routing is required because production and development share the same NGINX listener.

Example production site:

```nginx
server {
    listen 80;
    listen [::]:80;
    server_name vak.life www.vak.life;

    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
    }
}
```

Example development site:

```nginx
server {
    listen 80;
    listen [::]:80;
    server_name dev.vak.life;

    auth_basic "VAK.life Development";
    auth_basic_user_file /etc/nginx/.htpasswd-vak-life-dev;

    location / {
        proxy_pass http://127.0.0.1:3001;
        proxy_http_version 1.1;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
    }
}
```

The development authentication directives intentionally protect only the development virtual host. Store the password hash file outside the repository and restrict its permissions.

**KALA — SERVER:**

```bash
sudo nginx -t
sudo systemctl reload nginx
sudo nginx -T
```

Do not overwrite existing site files blindly. Inspect enabled sites and current configuration before changes. VAK.life also has a reusable NGINX template and deployment helper under `deploy/nginx/`; inspect and reuse those rather than creating competing configuration mechanisms.

## 6. Docker environment separation

The production checkout is under `/opt/vak-life-repo`. The development checkout is under `/opt/vak-life-dev`.

Production currently uses its repository `compose.yaml` and host port 3000. Development uses `/opt/vak-life-dev-compose.yaml` as an external Compose file so that its port, image and project identity can differ without modifying the shared repository Compose file.

Representative development Compose configuration:

```yaml
services:
  web:
    build:
      context: /opt/vak-life-dev
      dockerfile: Dockerfile
    image: vak-life-dev:local
    ports:
      - "127.0.0.1:3001:3000"
    env_file:
      - /opt/vak-life-dev/.env
    environment:
      NODE_ENV: production
      PORT: 3000
      HOSTNAME: "0.0.0.0"
    restart: unless-stopped
    init: true
```

Run development commands with the same explicit Compose project and file:

```bash
docker compose -p vak-life-dev -f /opt/vak-life-dev-compose.yaml config --quiet
docker compose -p vak-life-dev -f /opt/vak-life-dev-compose.yaml ps
docker compose -p vak-life-dev -f /opt/vak-life-dev-compose.yaml logs --tail 50 web
```

Keep production and development `.env` files separate, mode `600`, and excluded from Git. Never copy production secrets into development without a deliberate security review.

## 7. Cloudflare Tunnel configuration

The existing locally managed tunnel is named `vak-life-production`. Keep its existing tunnel UUID and credentials file; do not create a second tunnel simply to add the development hostname.

Representative ingress configuration (retain the actual existing `tunnel` and `credentials-file` values):

```yaml
tunnel: YOUR_TUNNEL_ID
credentials-file: /etc/cloudflared/YOUR_TUNNEL_ID.json

ingress:
  - hostname: vak.life
    service: http://127.0.0.1:80
  - hostname: www.vak.life
    service: http://127.0.0.1:80
  - hostname: dev.vak.life
    service: http://127.0.0.1:80
  - service: http_status:404
```

The catch-all rule returns 404 for unmatched hostnames. All three hostnames reach NGINX; NGINX chooses the correct application.

Validate and inspect a matching rule:

```bash
sudo cloudflared tunnel ingress validate
sudo cloudflared tunnel ingress rule https://vak.life
sudo cloudflared tunnel ingress rule https://dev.vak.life
```

Check service status and logs:

```bash
sudo systemctl status cloudflared --no-pager
sudo journalctl -u cloudflared -n 100 --no-pager
```

If a hostname DNS route must be created, first inspect Cloudflare DNS to avoid replacing an existing record. The CLI form is:

```bash
cloudflared tunnel route dns YOUR_TUNNEL_NAME YOUR_HOSTNAME
```

Do not share the tunnel UUID, credentials JSON, account certificate or tokens in screenshots or chat.

## 8. Cloudflare HTTPS and DNS configuration

1. Confirm the domain's nameservers at Hostinger point to the nameservers assigned by Cloudflare.
2. In Cloudflare DNS, inspect the production and development hostname records.
3. Confirm each hostname is routed to the intended tunnel target and is proxied.
4. Confirm Universal SSL covers the hostnames.
5. Review Always Use HTTPS and the zone's SSL/TLS mode.

Do not change DNS records without first identifying their purpose. Preserve email records (MX, SPF, DKIM and DMARC). A DNS lookup returning Cloudflare IP addresses proves DNS resolution, but does not by itself prove which tunnel target is configured; inspect the DNS record in the Cloudflare dashboard.

## 9. End-to-end verification

### 9.1 Local applications

```bash
curl -I http://127.0.0.1:3000
curl -I http://127.0.0.1:3001
docker compose ps
docker compose -p vak-life-dev -f /opt/vak-life-dev-compose.yaml ps
```

### 9.2 NGINX host routing and authentication

```bash
sudo nginx -t
curl -I -H "Host: vak.life" http://127.0.0.1
curl -I -H "Host: dev.vak.life" http://127.0.0.1
```

Expected: production returns the application's expected response; development returns `401 Unauthorized` without credentials.

### 9.3 Public HTTPS checks

```bash
curl -I https://vak.life
curl -I https://dev.vak.life
curl -I -u vakadmin https://dev.vak.life
```

Expected:
- `vak.life` returns the production application's expected success response (observed HTTP 200).
- `dev.vak.life` returns `401 Unauthorized` without credentials.
- Authenticated development returns the application's expected success response (observed HTTP 200).

`curl -u vakadmin` prompts for the password. Do not put the password directly in shell history or share it.

### 9.4 Current VAK.life verification snapshot

On 20 December 2026, the following checks were observed on Kala:

| Check | Observed result |
|---|---|
| `cloudflared tunnel ingress validate` | `OK` |
| Ingress rule for `dev.vak.life` | Matched development hostname rule |
| `cloudflared` systemd service | Active (running), tunnel connections registered |
| NGINX development host routing | HTTP 401 without credentials |
| DNS lookup for `dev.vak.life` | Cloudflare edge IP answers |
| `https://dev.vak.life` without credentials | HTTP/2 401 |
| `https://vak.life` | HTTP/2 200 |
| Authenticated `https://dev.vak.life` | HTTP/2 200 |

These are observed verification results at that time, not a guarantee of future availability. Browser verification and explicit inspection of the Cloudflare DNS record remain separate checks.

## 10. Troubleshooting

| Symptom | Check | Likely action |
|---|---|---|
| NGINX fails to start | `sudo nginx -t` | Correct the reported configuration error before reload. |
| NGINX serves default page | `sudo nginx -T`; inspect `sites-enabled` | Verify `server_name` and enabled site symlinks. |
| NGINX returns 502 | `curl -I` to the relevant local upstream; inspect Docker health/logs | Confirm correct container, port and application health. |
| Development returns 401 | Expected when credentials are absent | Authenticate; inspect `auth_basic` only if authorized access fails. |
| Development returns 404 | Check hostname ingress and NGINX `server_name` | Verify Cloudflare ingress and NGINX virtual host. |
| Tunnel service fails | `systemctl status cloudflared`; journal logs | Check YAML, tunnel UUID and credentials-file path. |
| Tunnel is disconnected | cloudflared journal and Cloudflare tunnel status | Check outbound connectivity, credentials and system clock. |
| DNS does not resolve | `dig dev.vak.life`; Cloudflare DNS records | Check nameserver delegation and hostname record. |
| HTTPS fails | `curl -Iv https://HOSTNAME`; Cloudflare SSL/TLS settings | Check certificate coverage and edge settings. |

Useful diagnostics:

```bash
sudo nginx -T
sudo journalctl -u nginx -n 100 --no-pager
sudo journalctl -u cloudflared -n 100 --no-pager
sudo ss -tulpn
docker ps -a
```

## 11. Routine operations

```bash
# NGINX
sudo nginx -t
sudo systemctl reload nginx
sudo systemctl status nginx --no-pager

# Cloudflare Tunnel
sudo systemctl status cloudflared --no-pager
sudo systemctl restart cloudflared
sudo journalctl -u cloudflared -f

# Production (run in /opt/vak-life-repo)
docker compose ps
docker compose logs --tail 100 web

# Development
docker compose -p vak-life-dev -f /opt/vak-life-dev-compose.yaml ps
docker compose -p vak-life-dev -f /opt/vak-life-dev-compose.yaml logs --tail 100 web
```

Always validate NGINX before reloading and inspect service status/logs after restarts.

## 12. Security and operational notes

- Cloudflare Tunnel uses outbound connections; public inbound router ports for website ingress are generally unnecessary.
- Do not expose the Docker daemon.
- Development is protected by NGINX Basic Authentication; keep the password hash file root-owned and readable only by the required NGINX group.
- Keep tunnel credentials and `.env` files out of Git.
- Production's current Docker port binding (`0.0.0.0:3000`) is a hardening item to address in Phase 11.3; do not assume the app port is inaccessible from the LAN or internet until verified.
- Back up NGINX site files, tunnel configuration and deployment configuration securely.
- Monitor disk usage, service health, logs and certificate status.
- This handbook describes the current routing architecture; deployment automation, host hardening, backups and monitoring are handled in subsequent Phase 11 work.

## 13. Reuse classification

| Asset | Classification | Reuse guidance |
|---|---|---|
| Hostname-based NGINX reverse proxy | Reusable | Parameterize hostnames and upstream ports. |
| Cloudflare Tunnel multi-hostname ingress | Reusable | Use separate tunnel credentials per project; add explicit hostname rules. |
| Basic Authentication pattern for non-production environments | Reusable | Store password hashes outside source control; use stronger centralized access controls where appropriate. |
| Separate Compose project and port mapping | Adaptable | Parameterize checkout paths, project names, ports and env files. |
| VAK.life domains, tunnel identity and host paths | Project-specific | Never copy blindly into another project. |

## 14. Official references

- [Cloudflare Tunnel — Get started](https://developers.cloudflare.com/tunnel/get-started/)
- [Cloudflare — Locally managed tunnels](https://developers.cloudflare.com/tunnel/features/locally-managed-tunnels/)
- [Cloudflare — Run cloudflared as a Linux service](https://developers.cloudflare.com/tunnel/features/locally-managed-tunnels/as-a-service/linux/)
- [Ubuntu — Install NGINX](https://ubuntu.com/server/docs/how-to/web-services/install-nginx/)

---

**Document status:** Updated architecture and operational handbook for the observed VAK.life production/development topology. Re-run the verification checklist after infrastructure changes; do not infer deployment status from documentation alone.
