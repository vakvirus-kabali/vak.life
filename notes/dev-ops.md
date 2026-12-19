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
