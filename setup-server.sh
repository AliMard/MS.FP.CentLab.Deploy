#!/usr/bin/env bash
set -euo pipefail

# Anti-sanction DNS servers (Shecan by default; override via DNS_PRIMARY / DNS_SECONDARY)
DNS_PRIMARY="${DNS_PRIMARY:-178.22.122.100}"
DNS_SECONDARY="${DNS_SECONDARY:-185.51.200.2}"
USE_CUSTOM_DNS=true

if [[ "${EUID}" -ne 0 ]]; then
  echo "Please run as root (e.g. sudo bash setup-server.sh)"
  exit 1
fi

apply_dns() {
  local d1="$1"
  local d2="$2"
  if systemctl is-active --quiet systemd-resolved; then
    mkdir -p /etc/systemd/resolved.conf.d
    cat > /etc/systemd/resolved.conf.d/anti-sanction.conf <<EOF
[Resolve]
DNS=${d1} ${d2}
Domains=~.
EOF
    systemctl restart systemd-resolved
    resolvectl flush-caches || true
  else
    [[ -f /etc/resolv.conf.bak ]] || cp /etc/resolv.conf /etc/resolv.conf.bak 2>/dev/null || true
    cat > /etc/resolv.conf <<EOF
nameserver ${d1}
nameserver ${d2}
EOF
  fi
}

restore_dns() {
  USE_CUSTOM_DNS=false
  if systemctl is-active --quiet systemd-resolved; then
    rm -f /etc/systemd/resolved.conf.d/anti-sanction.conf
    systemctl restart systemd-resolved
    resolvectl flush-caches || true
  elif [[ -f /etc/resolv.conf.bak ]]; then
    cp /etc/resolv.conf.bak /etc/resolv.conf
  fi
}

echo "==> Configuring anti-sanction DNS (${DNS_PRIMARY}, ${DNS_SECONDARY})..."
apply_dns "${DNS_PRIMARY}" "${DNS_SECONDARY}"

if ! getent ahosts archive.ubuntu.com >/dev/null 2>&1; then
  echo "==> Custom DNS (${DNS_PRIMARY}) cannot resolve from this network, restoring server default DNS..."
  restore_dns
fi

# Remove any broken Docker repo from a previous failed run before apt-get update
rm -f /etc/apt/sources.list.d/docker.list

echo "==> Updating Ubuntu packages..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get upgrade -y
apt-get install -y ca-certificates curl gnupg

echo "==> Installing Docker Engine & Docker Compose plugin..."
. /etc/os-release
DOCKER_INSTALLED=false

for DOCKER_APT_URL in \
  "https://mirrors.aliyun.com/docker-ce/linux/ubuntu" \
  "https://mirror.arvancloud.ir/docker-ce/linux/ubuntu"; do
  echo "==> Trying Docker repo: ${DOCKER_APT_URL}"
  rm -f /tmp/docker.gpg /etc/apt/keyrings/docker.gpg /etc/apt/sources.list.d/docker.list
  install -m 0755 -d /etc/apt/keyrings

  if curl -fsSL --connect-timeout 10 "${DOCKER_APT_URL}/gpg" -o /tmp/docker.gpg \
    && gpg --dearmor --yes -o /etc/apt/keyrings/docker.gpg < /tmp/docker.gpg 2>/dev/null; then
    rm -f /tmp/docker.gpg
    chmod a+r /etc/apt/keyrings/docker.gpg
    echo \
      "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] ${DOCKER_APT_URL} \
      ${VERSION_CODENAME} stable" > /etc/apt/sources.list.d/docker.list

    if apt-get update -y && apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin; then
      DOCKER_INSTALLED=true
      break
    fi
  fi
done

if [[ "${DOCKER_INSTALLED}" != "true" ]]; then
  echo "==> Docker CE mirrors unavailable, installing docker.io and docker-compose-v2 from Ubuntu repo..."
  rm -f /tmp/docker.gpg /etc/apt/sources.list.d/docker.list
  apt-get update -y
  apt-get install -y docker.io docker-compose-v2
fi

echo "==> Configuring Docker daemon..."
if [[ "${USE_CUSTOM_DNS}" == "true" ]]; then
  mkdir -p /etc/docker
  cat > /etc/docker/daemon.json <<EOF
{
  "dns": ["${DNS_PRIMARY}", "${DNS_SECONDARY}"]
}
EOF
fi

systemctl enable docker
systemctl restart docker

echo "==> Creating shared Docker network (centlab-net)..."
docker network inspect centlab-net >/dev/null 2>&1 || docker network create centlab-net

echo "==> Done! Docker version:"
docker --version
docker compose version
