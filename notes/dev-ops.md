<!-- Docker Commands -->

docker --version
docker compose version
docker info
wsl --status
wsl --version

<!-- ----===================------- -->

This is our first DevOps foundation lesson.

Virtual Machine Platform: Windows virtualization support
WSL 2: Linux environment inside Windows
Docker: Engine Runs containers
Docker Compose: Manages multiple containers

<!-- Deployment Architecture -->

       KABALI

Local Development
|
v
Git Branch
|
v
GitHub
|
v
GitHub Actions
|
v
Dell T150
Ubuntu Server
|
v
Docker Engine
|
v
Docker Container
|
v
VAK.life

<!-- ================To Access Kaala from Kabali -->

Test-NetConnection 192.168.1.7 -Port 22
ssh vakadmin@192.168.1.7
cd /opt/vak-life-repo
docker compose ps
docker compose logs --tails=30

<!-- ==========KAALA Sytem Checks======== -->

# 1. Confirm current directory

pwd

# 2. Inspect repository

cd /opt/vak-life-repo
git branch --show-current
git status -sb
git log -1 --oneline

# 3. Inspect Docker containers

docker ps -a

# 4. Inspect Docker Compose

docker compose ps

# 5. Inspect application configuration

docker compose config --services

# 6. Inspect Docker images

docker images

# 7. Check application response

curl -I http://127.0.0.1:3000

# 8. Check NGINX

sudo nginx -t
sudo systemctl status nginx --no-pager

# 9. Check available disk space

df -h
