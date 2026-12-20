# Cloudflare Tunnel and Nginx Reverse Proxy Handbook

**Purpose:** Reusable installation, configuration, verification and troubleshooting guide for publishing an application hosted on an Ubuntu server through Cloudflare Tunnel and Nginx.

**Validated project reference:** VAK.life on Kala (Dell PowerEdge T150), with commands run from Kabali (local workstation). Replace all project-specific values before reusing this guide.

## 1. Execution labels and placeholders

Every command is labelled with where it must run:

- **KALA — SERVER:** Ubuntu server, normally reached from Kabali over SSH.
- **KABALI — LOCAL:** Local workstation (PowerShell in the VAK.life setup).
- **CLOUDFLARE DASHBOARD:** Browser-based Cloudflare configuration.

Replace these placeholders:

| Placeholder | Meaning | VAK.life example |
|---|---|---|
| `YOUR_DOMAIN` | Root domain | `vak.life` |
| `YOUR_WWW_DOMAIN` | `www` hostname | `www.vak.life` |
| `YOUR_TUNNEL_NAME` | Human-readable tunnel name | `vak-life-production` |
| `YOUR_TUNNEL_ID` | Tunnel UUID | Keep your own UUID private where appropriate |
| `YOUR_UPSTREAM` | Nginx upstream host and port | `127.0.0.1:3000` |
| `YOUR_SERVER_USER` | Ubuntu login user | `vakadmin` |
| `YOUR_SERVER_IP` | Kala's LAN address | Use the current address shown on Kala |

Do not copy VAK.life domain names, tunnel IDs, IP addresses, usernames or credentials into another project's configuration without reviewing them. Never commit tunnel credential JSON files, account certificates, tokens, private keys or passwords.

## 2. Architecture and traffic flow

### Visual request and response diagram

The blue arrows represent the incoming request (visitor to application). The green arrows represent the response (application back to visitor). The diagram separates public internet traffic from the private, localhost-only connections on Kala.

![VAK.life Cloudflare, cloudflared, Nginx and Docker Next.js request and response architecture](vak-life-cloudflare-nginx-architecture.png)

> Diagram note: the tunnel is an encrypted connection between Cloudflare and `cloudflared`. The two HTTP hops shown inside Kala use loopback addresses and are not public endpoints.

### Editable flow diagram (Mermaid)

A public visitor connects to Cloudflare over HTTPS. Cloudflare terminates visitor TLS and forwards the request through the encrypted Cloudflare Tunnel to `cloudflared` on Kala. From there, traffic stays on Kala's loopback interface: `cloudflared` sends HTTP to Nginx at `127.0.0.1:80`, and Nginx sends HTTP to the application at `127.0.0.1:3000`.

```mermaid
flowchart TD
    A[Visitor browser] -->|Public HTTPS :443| B[Cloudflare DNS and edge]
    B -->|Encrypted Cloudflare Tunnel| C
    subgraph KALA[ Kala - private server ]
        direction TD
        C[cloudflared service]
        C -->|HTTP - loopback only| D[Nginx reverse proxy :80]
        D -->|HTTP - loopback only| E[Application container :3000]
        E -->|HTTP response - loopback| D
        D -->|HTTP response - loopback| C
    end
    C -->|Encrypted Cloudflare Tunnel| B
    B -->|Public HTTPS response| A
```

**Important HTTPS/HTTP distinction:** Public visitor access is HTTPS. The Cloudflare Tunnel transport between Cloudflare and Kala is encrypted. The two HTTP connections shown inside the Kala boundary are local loopback traffic only; they are not public HTTP endpoints and do not mean the website is being served to visitors over HTTP. `Always Use HTTPS` redirects public HTTP requests at Cloudflare's edge; it does not change these local service-to-service protocols. This architecture does not configure HTTPS on Nginx itself, so do not describe the Nginx listener as HTTPS or claim that Cloudflare-to-Nginx is a direct TLS connection.

## 3. Networking and security concepts

This section explains the services and protocols used in the VAK.life deployment, what each one does, and where it is configured.

### 3.1 DNS — Domain Name System

**What it is:** DNS is the internet's naming system. It translates a human-readable hostname such as `vak.life` into the network destination needed to reach a service.

**What it does in this setup:** Cloudflare is authoritative DNS for the domain after the domain's nameservers are delegated to Cloudflare. The `vak.life` and `www.vak.life` DNS routes point to the Cloudflare Tunnel hostname (`TUNNEL_ID.cfargotunnel.com`). Cloudflare then routes matching requests through the tunnel to Kala.

**Where we configure it:**

- **Hostinger (registrar/domain management):** configure the domain's nameserver delegation to the exact nameservers Cloudflare assigns. This tells the internet to ask Cloudflare for the domain's DNS records.
- **Cloudflare Dashboard → domain → DNS → Records:** manage the website's DNS records, including the tunnel CNAME routes.
- **Kala (cloudflared CLI):** `cloudflared tunnel route dns ...` can create the DNS route for a tunnel. This command creates/updates the record in the Cloudflare zone; it does not make Kala an authoritative DNS server.

**Remember:** Hostinger is where we delegate nameservers; Cloudflare is where we manage the active DNS zone and records. Keep email-related records (MX, SPF, DKIM and DMARC) intact when changing DNS.

### 3.2 SSL and TLS — securing connections

**SSL (Secure Sockets Layer):** SSL was an earlier protocol designed to secure network communication. It is obsolete and should not be used today. People still commonly say “SSL certificate,” but modern HTTPS uses TLS.

**TLS (Transport Layer Security):** TLS is the modern protocol that protects a connection. It provides:

- **Encryption:** helps prevent other parties from reading the traffic.
- **Integrity:** helps detect data modified in transit.
- **Authentication:** certificates help the browser verify that it is communicating with the intended website.

**What a certificate does:** A website certificate binds a domain name to a public key and is used during the TLS handshake. The certificate is not itself the encryption protocol; TLS uses it as part of establishing an authenticated, encrypted session.

**HTTPS:** HTTPS is HTTP carried over TLS. In this deployment, visitors use `https://vak.life` and Cloudflare presents the public-facing certificate. Cloudflare's edge handles the visitor-facing TLS connection. The Cloudflare Tunnel provides an encrypted connection from Cloudflare to `cloudflared` on Kala. The local `cloudflared → Nginx` and `Nginx → application` hops are HTTP over loopback, as shown in the architecture diagram.

**Where we configure it:**

- **Cloudflare Dashboard → domain → SSL/TLS → Overview:** choose the Cloudflare-to-origin SSL/TLS mode.
- **Cloudflare Dashboard → SSL/TLS → Edge Certificates:** review the edge certificate (including Universal SSL) and related HTTPS settings.
- **Cloudflare Dashboard → SSL/TLS → Edge Certificates:** enable settings such as Always Use HTTPS, where appropriate.
- **Nginx on Kala:** TLS would be configured here only if we deliberately choose to run HTTPS on the local origin hop. Our current tunnel configuration points to `http://127.0.0.1:80`, so Nginx is not currently serving HTTPS.

**Important for this architecture:** Do not assume that selecting a Cloudflare SSL/TLS mode encrypts every internal hop. The visitor-to-Cloudflare connection and Cloudflare Tunnel are encrypted; the two localhost HTTP hops remain HTTP.

### 3.3 CDN — Content Delivery Network

**What it is:** A CDN is a distributed network of servers (often called edge locations) that can deliver content closer to visitors. It can cache eligible content so repeat requests may be served from an edge location instead of always travelling to the origin server.

**What it does in this setup:** When the Cloudflare proxy is enabled for the website's DNS route, visitor traffic passes through Cloudflare's network. Cloudflare can provide CDN delivery and caching for eligible content, alongside edge security features. This does not mean our Next.js application is hosted on Cloudflare: the application still runs in Docker on Kala. Dynamic or non-cacheable responses may still be forwarded to the origin.

**Where we configure it:**

- **Cloudflare Dashboard → domain → DNS → Records:** the proxy status (orange cloud) controls whether supported HTTP(S) traffic is proxied through Cloudflare. Tunnel DNS routes are normally proxied.
- **Cloudflare Dashboard → Caching:** configure cache behaviour, cache rules and related settings.
- **Cloudflare Dashboard → Rules → Cache Rules:** create hostname/path-specific cache rules when needed. Dashboard labels can change over time.

**Remember:** DNS tells clients where a hostname is routed; the CDN is the edge network that can proxy and cache content. They are related in this deployment but are not the same thing. Avoid caching personalized pages, authenticated responses or dynamic content unless the application and cache rules are deliberately designed for it.

### 3.4 Quick comparison

| Concept | Main purpose | VAK.life configuration location |
|---|---|---|
| DNS | Maps hostnames to destinations | Nameserver delegation at Hostinger; records in Cloudflare DNS |
| SSL | Legacy predecessor to TLS; obsolete | Do not enable SSL; modern HTTPS uses TLS |
| TLS | Encrypts/authenticates connections and protects integrity | Cloudflare SSL/TLS settings for visitor edge; tunnel encryption for Cloudflare–Kala |
| CDN | Distributes and may cache eligible content near visitors | Cloudflare proxy/DNS status and Caching/Cache Rules |

## 4. Prerequisites

Before starting:

- An Ubuntu Server host with administrator (`sudo`) access.
- A domain added to a Cloudflare account.
- Permission to change the domain's nameservers at the registrar.
- A running application reachable locally on the server (example: `127.0.0.1:3000`).
- SSH access from Kabali to Kala.
- Outbound internet access from Kala.

**KABALI — LOCAL (PowerShell):** Connect to the server:

```powershell
ssh YOUR_SERVER_USER@YOUR_SERVER_IP
```

All subsequent KALA commands are run in that SSH session unless explicitly labelled otherwise.

## 5. Install and verify Nginx

### 4.1 Install the package

**KALA — SERVER (Ubuntu):**

```bash
sudo apt update
sudo apt install -y nginx
```

`apt update` refreshes package indexes. `apt install` installs Nginx and its dependencies.

### 4.2 Enable and check the service

**KALA — SERVER:**

```bash
sudo systemctl enable --now nginx
sudo systemctl status nginx --no-pager
nginx -v
```

Expected: service status reports `active (running)` and Nginx prints a version.

### 4.3 Check the local listener

**KALA — SERVER:**

```bash
sudo ss -tlnp | grep ':80'
curl -I http://127.0.0.1
```

Expected: Nginx listens on port 80 and curl receives an HTTP response. A default Nginx page is acceptable at this installation checkpoint.

## 6. Configure Nginx as a reverse proxy

Nginx receives the request from `cloudflared` and forwards it to the application. The VAK.life upstream is `127.0.0.1:3000`; change this for each application.

### 5.1 Install the template-rendering utility

The VAK.life deployment script uses `envsubst` to substitute only the upstream variable.

**KALA — SERVER:**

```bash
sudo apt install -y gettext-base
envsubst --version
```

### 5.2 Create a site configuration

**KALA — SERVER:** Create the site file:

```bash
sudo nano /etc/nginx/sites-available/YOUR_SITE
```

Use this template, replacing the domain names and upstream:

```nginx
server {
    listen 80;
    listen [::]:80;

    server_name YOUR_DOMAIN YOUR_WWW_DOMAIN;

    location / {
        proxy_pass http://YOUR_UPSTREAM;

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

Example values for VAK.life are `vak.life`, `www.vak.life` and `127.0.0.1:3000`.

### 5.3 Enable and validate the site

**KALA — SERVER:**

```bash
sudo ln -s /etc/nginx/sites-available/YOUR_SITE /etc/nginx/sites-enabled/YOUR_SITE
sudo nginx -t
sudo systemctl reload nginx
sudo systemctl status nginx --no-pager
```

If the default site conflicts with the new configuration, inspect the enabled sites first. Do not remove unrelated site configurations blindly.

### 5.4 Test the upstream and reverse proxy

**KALA — SERVER:**

```bash
curl -I http://127.0.0.1:3000
curl -I -H 'Host: YOUR_DOMAIN' http://127.0.0.1
```

The first command tests the application directly. The second sends a host header through Nginx. A successful application response confirms the local proxy path; use the application's expected status code (often `200`) as the acceptance criterion.

### 5.5 VAK.life existing deployment helper

The VAK.life infrastructure branch already contains:

- `deploy/nginx/vak-life.conf.template`
- `deploy/nginx/deploy-nginx.sh`

The script expects `VAK_UPSTREAM`, renders the template, backs up the previous config, checks `nginx -t`, and reloads Nginx. Reuse this implementation in VAK.life rather than manually creating a second competing config. Inspect the current script and template before running them in another environment. The script's example upstream is `127.0.0.1:3000`.

## 7. Add the domain to Cloudflare

### 6.1 Add the website and change nameservers

**CLOUDFLARE DASHBOARD:**

1. Add the domain to the Cloudflare account.
2. Review the DNS records Cloudflare imports.
3. At the domain registrar, replace the existing authoritative nameservers with the exact Cloudflare nameservers assigned to the zone.
4. Wait for Cloudflare to confirm the nameserver change and the zone to become active.

Do not delete mail-related DNS records (MX, SPF, DKIM, DMARC) unless you understand their purpose. DNS migration can affect email as well as the website.

### 6.2 DNS records for a tunnel

For a locally managed tunnel, the DNS route points each public hostname to:

```text
YOUR_TUNNEL_ID.cfargotunnel.com
```

The simplest route creation method is the `cloudflared tunnel route dns` command in Section 7. Cloudflare creates the proxied CNAME record. If records are managed manually, verify that the CNAME target is the exact tunnel UUID hostname and that proxying is enabled.

## 8. Install and configure Cloudflare Tunnel

Cloudflare Tunnel uses the `cloudflared` daemon to establish an outbound connection from Kala to Cloudflare. This avoids exposing the origin server directly to the public internet.

### 7.1 Install cloudflared on Ubuntu

**KALA — SERVER:**

```bash
sudo mkdir -p --mode=0755 /usr/share/keyrings
curl -fsSL https://pkg.cloudflare.com/cloudflare-main.gpg | sudo tee /usr/share/keyrings/cloudflare-main.gpg >/dev/null

echo "deb [signed-by=/usr/share/keyrings/cloudflare-main.gpg] https://pkg.cloudflare.com/cloudflared any main" | sudo tee /etc/apt/sources.list.d/cloudflared.list

sudo apt-get update
sudo apt-get install -y cloudflared
cloudflared --version
```

This adds Cloudflare's signed APT repository and installs the package. Check the official Cloudflare installation documentation for supported Ubuntu releases and current package instructions before reusing this on a different distribution.

### 7.2 Authenticate and create a locally managed tunnel

**KALA — SERVER:**

```bash
cloudflared tunnel login
cloudflared tunnel create YOUR_TUNNEL_NAME
cloudflared tunnel list
```

`cloudflared tunnel login` opens an authorization flow. Complete the browser authorization and select the correct Cloudflare zone. The command creates an account certificate. `tunnel create` creates a named tunnel and a tunnel credentials JSON file; note the UUID and file path.

Treat both the account certificate and tunnel credentials as secrets. Do not paste their contents into chat, commit them, or place them in a public project directory.

> If the tunnel was created through the Cloudflare dashboard instead, use the tunnel's existing UUID and credentials. Do not create a duplicate tunnel just to follow this CLI sequence.

### 7.3 Store credentials securely

For the VAK.life service configuration, credentials were placed under `/etc/cloudflared` and restricted to root.

**KALA — SERVER:** Use the actual generated filename. Do not overwrite an existing credentials file without checking it first.

```bash
sudo install -d -m 700 -o root -g root /etc/cloudflared
sudo install -m 600 -o root -g root /path/to/YOUR_TUNNEL_ID.json /etc/cloudflared/YOUR_TUNNEL_ID.json
sudo ls -l /etc/cloudflared
```

Expected: the JSON file is owned by root and has mode `-rw-------` (600). The source path is only an example; use the exact path created by `cloudflared tunnel create`.

### 7.4 Create the tunnel configuration

**KALA — SERVER:**

```bash
sudo nano /etc/cloudflared/config.yml
```

Configuration template:

```yaml
tunnel: YOUR_TUNNEL_ID
credentials-file: /etc/cloudflared/YOUR_TUNNEL_ID.json

ingress:
  - hostname: YOUR_DOMAIN
    service: http://127.0.0.1:80
  - hostname: YOUR_WWW_DOMAIN
    service: http://127.0.0.1:80
  - service: http_status:404
```

The final catch-all rule is required. It returns 404 for hostnames that do not match a published hostname.

**KALA — SERVER:** Validate the configuration:

```bash
sudo cloudflared --config /etc/cloudflared/config.yml tunnel ingress validate
sudo cloudflared --config /etc/cloudflared/config.yml tunnel ingress rule https://YOUR_DOMAIN
```

The validation command should report a valid ingress configuration. The rule test should identify the matching hostname rule.

### 7.5 Create DNS routes

**KALA — SERVER:**

```bash
cloudflared tunnel route dns YOUR_TUNNEL_NAME YOUR_DOMAIN
cloudflared tunnel route dns YOUR_TUNNEL_NAME YOUR_WWW_DOMAIN
```

Expected: Cloudflare creates proxied DNS routes pointing to the tunnel. If the command reports an existing record conflict, inspect the DNS zone first. Remove or replace only the stale record after confirming it is no longer needed.

### 7.6 Install and run the system service

Cloudflare's Linux service installer must be able to read the intended config. Because `sudo` changes the home directory to `/root`, use the explicit config path when needed.

**KALA — SERVER:**

```bash
sudo cloudflared --config /etc/cloudflared/config.yml service install
sudo systemctl enable --now cloudflared
sudo systemctl status cloudflared --no-pager
```

If a service already exists, inspect it rather than installing a duplicate:

```bash
sudo systemctl cat cloudflared
sudo systemctl status cloudflared --no-pager
```

Expected: `cloudflared` is `active (running)` and the tunnel appears Healthy in Cloudflare's Tunnels dashboard.

### 7.7 Check tunnel connectivity

**KALA — SERVER:**

```bash
sudo journalctl -u cloudflared -n 100 --no-pager
sudo journalctl -u cloudflared -f
```

Use `Ctrl+C` to stop following logs. A healthy tunnel should establish connections to Cloudflare without repeated authentication or origin-connection errors.

## 9. Configure Cloudflare HTTPS

**CLOUDFLARE DASHBOARD:**

1. Open the domain's **SSL/TLS** settings.
2. Confirm that Cloudflare Universal SSL is active for the hostnames.
3. For this architecture, use the documented SSL/TLS mode appropriate to the origin design. VAK.life was configured with **Full** while the tunnel forwarded to local HTTP Nginx. Do not select **Full (strict)** unless the origin side is configured with a certificate that Cloudflare can validate for that connection.
4. Enable **Always Use HTTPS** if HTTP requests should redirect to HTTPS.
5. Keep the minimum TLS version and other security settings aligned with the project's security policy.

**TLS note:** With Cloudflare Tunnel, the origin connection from Cloudflare to `cloudflared` is carried through the encrypted tunnel. The local service URL in the tunnel config can remain `http://127.0.0.1:80`. Do not install Certbot or expose port 80/443 publicly just to make the visitor connection HTTPS; those are separate architecture choices.

## 10. End-to-end verification checklist

Run checks in order so failures can be isolated by layer.

### 9.1 Local application

**KALA — SERVER:**

```bash
docker ps
curl -I http://127.0.0.1:3000
```

Expected: application container is running and the local app returns its expected HTTP response.

### 9.2 Nginx

**KALA — SERVER:**

```bash
sudo nginx -t
sudo systemctl is-active nginx
sudo ss -tlnp | grep ':80'
curl -I -H 'Host: YOUR_DOMAIN' http://127.0.0.1
```

Expected: syntax test succeeds, service is `active`, port 80 is listening, and the host-header request reaches the application.

### 9.3 Cloudflared

**KALA — SERVER:**

```bash
cloudflared --version
sudo systemctl is-active cloudflared
sudo journalctl -u cloudflared -n 50 --no-pager
```

Expected: installed version is shown, service is `active`, and logs show successful tunnel connections.

### 9.4 Public DNS and HTTPS

**KABALI — LOCAL (PowerShell):**

```powershell
Resolve-DnsName YOUR_DOMAIN
Resolve-DnsName YOUR_WWW_DOMAIN
curl.exe -I http://YOUR_DOMAIN
curl.exe -I https://YOUR_DOMAIN
curl.exe -Iv https://YOUR_DOMAIN
```

Expected:
- DNS resolves to Cloudflare-managed answers.
- HTTP returns a redirect to HTTPS when Always Use HTTPS is enabled.
- HTTPS returns the expected application response (typically `200 OK`).
- Verbose curl output completes a TLS handshake and shows a valid certificate chain.

Cloudflare-proxied DNS answers are not necessarily the tunnel CNAME itself when queried publicly; this is normal. Verify the CNAME target in the Cloudflare dashboard if needed.

### 9.5 Confirm redirect behavior

**KABALI — LOCAL:**

```powershell
curl.exe -I http://YOUR_DOMAIN
curl.exe -I -L http://YOUR_DOMAIN
```

Expected: first response is a redirect (commonly `301` or `308`); the `-L` request follows it and reaches the HTTPS endpoint.

## 11. Troubleshooting reference

Start with the layer that is failing. Do not change multiple components at once.

| Symptom | Where to diagnose | Commands / checks | Likely next action |
|---|---|---|---|
| Nginx will not start | KALA | `sudo nginx -t`; `sudo journalctl -u nginx -n 100 --no-pager` | Fix the exact syntax/config error before reload or restart. |
| Port 80 is not listening | KALA | `sudo ss -tlnp \| grep ':80'`; `sudo systemctl status nginx` | Start Nginx; check port conflicts and enabled sites. |
| Nginx returns 502 | KALA | `curl -I http://127.0.0.1:3000`; `docker ps`; `docker logs --tail 100 CONTAINER` | App may be stopped, unhealthy, or listening on another port/interface. |
| Nginx serves the default page | KALA | `ls -l /etc/nginx/sites-enabled/`; `sudo nginx -T` | Check `server_name`, enabled symlink and default-site conflict. |
| Tunnel service fails | KALA | `sudo systemctl status cloudflared`; `sudo journalctl -u cloudflared -n 100 --no-pager` | Check config path, YAML indentation, tunnel UUID and credentials-file path. |
| Tunnel shows DOWN / no connections | KALA + Dashboard | `sudo journalctl -u cloudflared -f`; check tunnel status in Cloudflare | Confirm outbound connectivity, system clock, credentials and tunnel process. |
| DNS does not resolve | KABALI + Dashboard | `Resolve-DnsName YOUR_DOMAIN`; inspect Cloudflare DNS records and registrar nameservers | Confirm nameserver delegation and tunnel DNS route. Allow for DNS propagation. |
| Cloudflare Error 1033 | Dashboard + KALA | Check tunnel Healthy status; `sudo systemctl status cloudflared` | Cloudflare cannot find a healthy tunnel connection; inspect tunnel service/logs. |
| Cloudflare Error 1003 | Dashboard | Inspect DNS records for the hostname | Remove conflicting/stale records only after identifying the correct tunnel CNAME route. |
| HTTP works but HTTPS fails | KABALI + Dashboard | `curl.exe -Iv https://YOUR_DOMAIN`; inspect SSL/TLS and Universal SSL status | Check certificate issuance, hostname coverage and Cloudflare SSL/TLS settings. |
| HTTP does not redirect | Dashboard | `curl.exe -I http://YOUR_DOMAIN` | Confirm Always Use HTTPS is enabled for the zone/hostname. |
| Public site times out | All layers | Run Sections 9.1–9.4 in order | Find the first failing hop; verify tunnel, Nginx and application independently. |

### Useful deeper diagnostics

**KALA — SERVER:**

```bash
# Nginx full effective configuration
sudo nginx -T

# Nginx service logs
sudo journalctl -u nginx -n 200 --no-pager

# Cloudflared service definition and logs
sudo systemctl cat cloudflared
sudo journalctl -u cloudflared -n 200 --no-pager

# Listening ports and processes
sudo ss -tulpn

# Hostname resolution from the server
getent hosts YOUR_DOMAIN

# Application containers and recent logs
docker ps -a
docker logs --tail 200 YOUR_CONTAINER
```

**KABALI — LOCAL (PowerShell):**

```powershell
# DNS lookup
Resolve-DnsName YOUR_DOMAIN

# Test public HTTPS
Test-NetConnection YOUR_DOMAIN -Port 443

# Inspect HTTP headers and TLS
curl.exe -Iv https://YOUR_DOMAIN
```

A failed ping is not proof that HTTPS is unavailable; many networks block ICMP. Use DNS lookup, TCP connection tests and curl for the relevant service.

## 12. Routine operations

**KALA — SERVER:**

```bash
# Nginx
sudo nginx -t
sudo systemctl reload nginx
sudo systemctl restart nginx
sudo systemctl status nginx --no-pager

# Cloudflare Tunnel
sudo systemctl status cloudflared --no-pager
sudo systemctl restart cloudflared
sudo journalctl -u cloudflared -f

# Application container (run from its Compose project directory)
docker compose ps
docker compose logs --tail 100
docker compose restart
```

Use `reload` for a validated Nginx configuration change. Use `restart` when a service needs a full stop/start cycle. Always check status and logs after a restart.

## 13. Security and operational notes

- Keep only the required services reachable. With Cloudflare Tunnel, public inbound HTTP/HTTPS ports on the router are generally not required for website ingress; `cloudflared` makes outbound connections to Cloudflare.
- Do not expose the Docker daemon or application port 3000 publicly.
- Keep SSH access restricted and preserve a tested administrative access path.
- Protect `/etc/cloudflared` and credential files. Do not include secrets in backups that are accessible to untrusted users.
- Back up Nginx site files, Cloudflare configuration and relevant deployment configuration securely.
- Monitor disk usage, service status, system updates and logs.
- Review Cloudflare's current connectivity requirements if an outbound firewall is restrictive; Cloudflare Tunnel commonly requires outbound connectivity to Cloudflare on port `7844`.
- This guide does not cover application deployment pipelines, PostgreSQL, application-specific environment variables, or a full host security-hardening baseline.

## 14. Reuse classification

| Asset | Classification | Reuse guidance |
|---|---|---|
| Nginx reverse-proxy pattern | Reusable | Change hostnames, upstream and application-specific headers as needed. |
| Nginx deployment template/script | Adaptable | VAK.life already has a script and template; review before reuse. |
| Cloudflare Tunnel installation and systemd procedure | Reusable | Use a new tunnel and credentials per environment. |
| DNS and HTTPS verification commands | Reusable | Replace hostnames and expected application response. |
| Troubleshooting sequence | Reusable | Diagnose application → Nginx → tunnel → DNS/Cloudflare. |
| Domain, tunnel UUID, hostnames and upstream | Project-specific | Never copy blindly into another project. |

## 15. Official references

- [Cloudflare Tunnel — Get started](https://developers.cloudflare.com/tunnel/get-started/)
- [Cloudflare — Create a locally managed tunnel](https://developers.cloudflare.com/tunnel/features/locally-managed-tunnels/create-local-tunnel/)
- [Cloudflare — Run cloudflared as a Linux service](https://developers.cloudflare.com/tunnel/features/locally-managed-tunnels/as-a-service/linux/)
- [Cloudflare — Downloads](https://developers.cloudflare.com/tunnel/downloads/)
- [Ubuntu — Install Nginx](https://ubuntu.com/server/docs/how-to/web-services/install-nginx/)

---

**Document status:** Reusable installation and operations guide. The VAK.life values and architecture are examples from the project; repeat the verification checklist in each new environment before calling its deployment operational.
