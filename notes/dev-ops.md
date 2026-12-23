# VAK.life DevOps Notes

These notes contain quick operational commands. For the full delivery
workflow, see the [VAK.life CI/CD Handbook](VAK-life-CI-CD-Handbook.md).

## 1. Local environment checks --- Kabali

Run in PowerShell:

```powershell
docker --version
docker compose version
docker info
wsl --status
wsl --version
node -v
npm -v
git --version
```

## 2. Infrastructure concepts

- **Virtual Machine Platform:** Windows virtualization support used by
  WSL 2.
- **WSL 2:** Linux environment integrated with Windows.
- **Docker Engine:** Builds and runs containers.
- **Docker Compose:** Defines and manages application services.
- **GitHub Actions:** Automates CI checks and deployment workflow
  jobs.
- **GHCR:** Stores Docker images published by the workflow.
- **Self-hosted runner:** Executes deployment jobs on Kala.

## 3. Delivery architecture

```text
Kabali — local development
          |
          v
Feature branch -> GitHub -> Pull request -> CI checks
          |
          v
         DEV
          |
          v
GitHub Actions -> GHCR -> Self-hosted runner on Kala
          |
          v
Development Docker Compose -> NGINX -> dev.vak.life

After development validation and production promotion:

        MASTER
          |
          v
GitHub Actions -> GHCR -> Self-hosted runner on Kala
          |
          v
Production Docker Compose -> NGINX -> vak.life
```

## 4. Access Kala from Kabali

```powershell
Test-NetConnection 192.168.1.7 -Port 22
ssh vakadmin@192.168.1.7
```

Use the server's current address if the local network address changes.

## 5. Kala system checks

```bash
# Confirm current directory
pwd

# Inspect production repository
cd /opt/vak-life-repo
git branch --show-current
git status -sb
git log -1 --oneline

# Inspect containers and images
docker ps -a
docker images

# Inspect production Compose service
docker compose -p vak-life-repo \
  -f /opt/vak-life-repo/compose.yaml ps

# Inspect recent production application logs
docker compose -p vak-life-repo \
  -f /opt/vak-life-repo/compose.yaml logs --tail=100 web

# Check application response
curl -I http://127.0.0.1:3000

# Check NGINX
sudo nginx -t
sudo systemctl status nginx --no-pager

# Check disk capacity
df -h
```

## 6. Development environment checks

```bash
docker compose -p vak-life-dev \
  -f /opt/vak-life-dev-compose.yaml ps

docker compose -p vak-life-dev \
  -f /opt/vak-life-dev-compose.yaml logs --tail=100 web

curl -I http://127.0.0.1:3001
```

## 7. GitHub Actions runner checks

```bash
cd /opt/actions-runner
sudo ./svc.sh status
sudo -u vakadmin docker ps
```

The runner must be online and able to access Docker for deployment jobs
to execute.

## 8. Security Checks

<!-- We inspect Firewall, Ports, Cloudflared SSH Security Fail2Ban Docker containers and system updates -->

echo "===== 1. FIREWALL ====="
sudo ufw status verbose

echo
echo "===== 2. LISTENING PORTS ====="
sudo ss -tulpen

echo
echo "===== 3. CLOUDFLARED SERVICE ====="
sudo systemctl status cloudflared --no-pager

echo
echo "===== 4. SSH SECURITY SETTINGS ====="
sudo sshd -T | grep -E \
'^(port|permitrootlogin|passwordauthentication|pubkeyauthentication|permitempty passwords|maxauthtries)'

echo
echo "===== 5. FAIL2BAN ====="
if command -v fail2ban-client >/dev/null 2>&1; then
sudo fail2ban-client status
else
echo "Fail2ban is not installed."
fi

echo
echo "===== 6. DOCKER CONTAINERS ====="
sudo docker ps --format \
'table {{.Names}}\t{{.Ports}}\t{{.Status}}'

echo
echo "===== 7. SYSTEM UPDATES ====="
sudo apt list --upgradable 2>/dev/null

## 9. Documentation

- [VAK.life CI/CD Handbook](VAK-life-CI-CD-Handbook.md) --- CI/CD
  flow, workflow jobs, GHCR, deployment, runner, verification and
  troubleshooting.
- [VAK.life Engineering Handbook](VAK-life-Engineering-Handbook.md)
  --- local development and Docker engineering foundation.
- [Cloudflare and NGINX architecture
  handbook](cloudflare-nginx-handbook-with-architecture.md) ---
  external routing and reverse proxy architecture.
- [Ubuntu server setup and
  troubleshooting](ubuntu-server-setup-and-troubleshooting.md) ---
  host setup and server operations.

**Safety:** Identify the correct Compose project and file before running
commands. Do not delete volumes or environment files as a routine
troubleshooting step.
