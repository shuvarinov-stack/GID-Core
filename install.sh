#!/bin/sh
set -eu
umask 077
[ "$(id -u)" = 0 ] || { echo "Run as root"; exit 1; }
[ -f /etc/openwrt_release ] || { echo "OpenWrt required"; exit 1; }
case "$(uname -m)" in aarch64) arch=arm64;; x86_64) arch=amd64;; *) echo "Unsupported architecture"; exit 1;; esac
for f in /etc/gid-core /usr/bin/gid-core /etc/init.d/gid-core; do
 [ ! -e "$f" ] || { echo "Existing GID: installation refused"; exit 1; }
done
command -v wget >/dev/null
command -v sha256sum >/dev/null
command -v tar >/dev/null
free_kb=$(df -Pk /overlay | awk 'NR==2 {print $4}')
[ "${free_kb:-0}" -ge 90000 ] || { echo "Need 90 MB free overlay"; exit 1; }
netstat -lntup 2>/dev/null | grep -Eq ':(17891|19091)[[:space:]]' && { echo "Port occupied"; exit 1; }
work=$(mktemp -d /tmp/gid-install.XXXXXX)
trap 'rm -rf "$work"' EXIT
base=https://github.com/shuvarinov-stack/GID-Core/releases/download/v0.2.0-installer.1
cd "$work"
wget -O SHA256SUMS "$base/SHA256SUMS"
wget -O "gid-$arch.tar.gz" "$base/gid-$arch.tar.gz"
grep "  gid-$arch.tar.gz$" SHA256SUMS > selected.sha
sha256sum -c selected.sha
mkdir -p /etc/gid-core
trap '/etc/init.d/gid-core stop 2>/dev/null || true; rm -f /etc/init.d/gid-core /usr/bin/gid-core; rm -rf /etc/gid-core "$work"' EXIT
tar -xzf "gid-$arch.tar.gz" -C /etc/gid-core
mv /etc/gid-core/gid-core /usr/bin/gid-core
chmod 755 /usr/bin/gid-core
secret=$(tr -d '-' </proc/sys/kernel/random/uuid)
cat > /etc/gid-core/config.yaml <<EOF
mixed-port: 17891
allow-lan: false
bind-address: 127.0.0.1
mode: rule
external-controller: 127.0.0.1:19091
external-ui: ui
secret: "$secret"
tun:
  enable: false
dns:
  enable: false
rules:
  - MATCH,DIRECT
EOF
cat > /etc/init.d/gid-core <<'EOF'
#!/bin/sh /etc/rc.common
START=95
STOP=10
USE_PROCD=1
start_service() {
 procd_open_instance
 procd_set_param command /usr/bin/gid-core -d /etc/gid-core -f /etc/gid-core/config.yaml
 procd_set_param stdout 1
 procd_set_param stderr 1
 procd_close_instance
}
EOF
chmod 755 /etc/init.d/gid-core
/usr/bin/gid-core -t -d /etc/gid-core -f /etc/gid-core/config.yaml
/etc/init.d/gid-core start
sleep 3
pidof gid-core >/dev/null
/etc/init.d/gid-core enable
trap 'rm -rf "$work"' EXIT
echo "GID INSTALLED (isolated test mode)"
echo "SSH tunnel: ssh -L 19091:127.0.0.1:19091 root@ROUTER_IP"
echo "Panel: http://127.0.0.1:19091/ui/"
echo "Read secret locally: grep '^secret:' /etc/gid-core/config.yaml"
