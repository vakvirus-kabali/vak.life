<!-- Please connect to Server Root folder via SSH. -->

ssh vakadmin@192.168.1.7

<!-- Please check the Firewall status and Verbrose is for additional details followed by NODE, PORTS, NGINX, CLOUDFLARED -->

echo "=== FIREWALL ==="
sudo ufw status verbose

echo "=== NODE ==="
node -v
npm -v
which node

echo "=== PORTS ==="
sudo ss -ltnp | grep -E ':(22|3000|3001|3002)\b' || true

echo "=== NGINX ==="
sudo nginx -t

echo "=== CLOUDFLARED ==="
sudo systemctl is-active cloudflared

<!-- Inspect existing deployments -->

docker ps
docker compose ls
ls -la /opt
sudo nginx -T 2>/dev/null | grep -E 'server_name|proxy_pass'
