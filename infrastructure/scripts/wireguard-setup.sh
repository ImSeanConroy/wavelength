#!/bin/bash
# First-boot setup for the WireGuard server (Amazon Linux 2023).

set -euxo pipefail
exec > >(tee -a /var/log/wireguard-setup.log) 2>&1

# --- Packages ---------------------------------------------------------

echo latest > /etc/dnf/vars/releasever
dnf upgrade -y
dnf install -y iptables-nft dnf-automatic

if ! dnf install -y wireguard-tools; then
  dnf install -y git make gcc
  git clone --depth 1 https://git.zx2c4.com/wireguard-tools /tmp/wireguard-tools
  make -C /tmp/wireguard-tools/src
  make -C /tmp/wireguard-tools/src install WITH_WGQUICK=yes WITH_SYSTEMDUNITS=yes
  rm -rf /tmp/wireguard-tools
  systemctl daemon-reload
fi
wg --version

sed -i -e 's/^upgrade_type.*/upgrade_type = security/' -e 's/^apply_updates.*/apply_updates = yes/' /etc/dnf/automatic.conf
systemctl enable --now dnf-automatic.timer

# --- IP forwarding ----------------------------------------------------

cat > /etc/sysctl.d/99-wireguard.conf <<'EOF'
net.ipv4.ip_forward = 1
net.ipv6.conf.all.forwarding = 1
EOF
sysctl --system

# --- Server keys ------------

mkdir -p /etc/wireguard && chmod 700 /etc/wireguard
if [ ! -f /etc/wireguard/server_private.key ]; then
  (umask 077; wg genkey | tee /etc/wireguard/server_private.key | wg pubkey > /etc/wireguard/server_public.key)
fi

# --- Server config ----------------------------------------------------

WAN_IF=$(ip route show default | awk '{print $5; exit}')
SERVER_PRIV=$(cat /etc/wireguard/server_private.key)
echo "WAN interface: $WAN_IF"

cat > /etc/wireguard/wg0.conf <<EOF
[Interface]
Address    = 10.8.0.1/24, fd42:8::1/64
ListenPort = 51820
PrivateKey = ${SERVER_PRIV}

PostUp   = iptables -A FORWARD -i %i -j ACCEPT; iptables -A FORWARD -o %i -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT; iptables -t nat -A POSTROUTING -s 10.8.0.0/24 -o ${WAN_IF} -j MASQUERADE
PostDown = iptables -D FORWARD -i %i -j ACCEPT; iptables -D FORWARD -o %i -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT; iptables -t nat -D POSTROUTING -s 10.8.0.0/24 -o ${WAN_IF} -j MASQUERADE
EOF
chmod 600 /etc/wireguard/wg0.conf

systemctl enable --now wg-quick@wg0
wg show
echo "SERVER PUBLIC KEY: $(cat /etc/wireguard/server_public.key)"
