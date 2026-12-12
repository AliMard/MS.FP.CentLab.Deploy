#!/usr/bin/env bash
set -euo pipefail

# Anti-sanction DNS servers (Shecan by default; override via DNS_PRIMARY / DNS_SECONDARY)
DNS_PRIMARY="${DNS_PRIMARY:-178.22.122.100}"
DNS_SECONDARY="${DNS_SECONDARY:-185.51.200.2}"

if [[ "${EUID}" -ne 0 ]]; then
  echo "Please run as root (e.g. sudo bash setup-server.sh)"
  exit 1
fi

echo "==> Configuring anti-sanction DNS (${DNS_PRIMARY}, ${DNS_SECONDARY})..."
if systemctl is-active --quiet systemd-resolved; then
  mkdir -p /etc/systemd/resolved.conf.d
  cat > /etc/systemd/resolved.conf.d/anti-sanction.conf <<EOF
[Resolve]
DNS=${DNS_PRIMARY} ${DNS_SECONDARY}
FallbackDNS=10.202.10.202 10.202.10.102
Domains=~.
EOF
  systemctl restart systemd-resolved
  resolvectl flush-caches || true
else
  cp /etc/resolv.conf /etc/resolv.conf.bak 2>/dev/null || true
  cat > /etc/resolv.conf <<EOF
nameserver ${DNS_PRIMARY}
nameserver ${DNS_SECONDARY}
EOF
fi

echo "==> Verifying DNS resolution for download.docker.com..."
getent ahostsv4 download.docker.com | head -n 2 || true

echo "==> Updating Ubuntu packages..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get upgrade -y
apt-get install -y ca-certificates curl gnupg

echo "==> Installing Docker Engine & Docker Compose plugin..."
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg

. /etc/os-release
echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu \
  ${VERSION_CODENAME} stable" > /etc/apt/sources.list.d/docker.list

apt-get update -y
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

echo "==> Configuring Docker daemon DNS..."
mkdir -p /etc/docker
cat > /etc/docker/daemon.json <<EOF
{
  "dns": ["${DNS_PRIMARY}", "${DNS_SECONDARY}"]
}
EOF

systemctl enable docker
systemctl restart docker

echo "==> Creating shared Docker network (centlab-net)..."
docker network inspect centlab-net >/dev/null 2>&1 || docker network create centlab-net

echo "==> Done! Docker version:"
docker --version
docker compose version
