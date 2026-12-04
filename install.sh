#!/bin/sh
set -eu
umask 077
[ "$(id -u)" = 0 ] || { echo "Run as root"; exit 1; }
[ -f /etc/openwrt_release ] || { echo "OpenWrt required"; exit 1; }
case "$(uname -m)" in aarch64) arch=arm64;; x86_64) arch=amd64;; *) echo "Unsupported architecture"; exit 1;; esac
for f in /etc/gid-core /usr/bin/gid-core /etc/init.d/gid-core /usr/bin/gid; do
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
base=https://github.com/shuvarinov-stack/GID-Core/releases/download/v0.2.0-installer.3
cd "$work"
wget -O SHA256SUMS "$base/SHA256SUMS"
wget -O "gid-$arch.tar.gz" "$base/gid-$arch.tar.gz"
grep "  gid-$arch.tar.gz$" SHA256SUMS > selected.sha
sha256sum -c selected.sha
mkdir -p /etc/gid-core
trap '/etc/init.d/gid-core stop 2>/dev/null || true; /etc/init.d/gid-core disable 2>/dev/null || true; rm -f /etc/init.d/gid-core /usr/bin/gid-core /usr/bin/gid; rm -rf /etc/gid-core "$work"' EXIT
tar -xzf "gid-$arch.tar.gz" -C /etc/gid-core
mv /etc/gid-core/gid-core /usr/bin/gid-core
chmod 755 /usr/bin/gid-core
secret=$(tr -d '-' </proc/sys/kernel/random/uuid)
printf 'HTTPS subscription URL (required): '
IFS= read -r url
case "$url" in https://*) ;; *) echo "HTTPS URL required"; exit 1;; esac
printf 'HWID (optional): '
IFS= read -r hwid
# Quote untrusted input as YAML scalar, not executable shell.
url=$(printf '%s' "$url" | sed "s/'/''/g")
hwid=$(printf '%s' "$hwid" | sed "s/'/''/g")
mkdir -p /etc/gid-core/providers /etc/gid-core/rules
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
  enable: true
  ipv6: false
  enhanced-mode: redir-host
  nameserver: [1.1.1.1, 8.8.8.8]
  proxy-server-nameserver: [1.1.1.1, 8.8.8.8]
profile:
  store-selected: true
proxy-providers:
  Subscription:
    type: http
    proxy: DIRECT
    path: ./providers/subscription.yaml
    url: '$url'
    interval: 43200
    health-check:
      enable: true
      url: https://www.gstatic.com/generate_204
      interval: 60
      timeout: 8000
      lazy: false
EOF
if [ -n "$hwid" ]; then
cat >> /etc/gid-core/config.yaml <<EOF
    header:
      x-hwid:
        - '$hwid'
EOF
fi
cat >> /etc/gid-core/config.yaml <<'EOF'
proxy-groups:
  - name: AUTO
    type: fallback
    use: [Subscription]
    url: https://www.gstatic.com/generate_204
    interval: 60
    timeout: 8000
    lazy: false
    empty-fallback: REJECT
  - name: AI
    type: select
    proxies: [AUTO]
    use: [Subscription]
    filter: '(?i)(ИИ|AI)'
  - name: YouTube
    type: fallback
    use: [Subscription]
    filter: '(?i)youtube`.*'
    url: https://www.youtube.com/generate_204
    expected-status: 204
    interval: 60
    timeout: 8000
    lazy: false
    empty-fallback: REJECT
  - name: TORRENT
    type: fallback
    use: [Subscription]
    filter: '(?i)bittorrent'
    url: https://www.gstatic.com/generate_204
    interval: 60
    timeout: 8000
    lazy: false
    empty-fallback: REJECT
rule-providers:
  blocked-ru:
    type: http
    behavior: domain
    format: mrs
    url: https://github.com/legiz-ru/mihomo-rule-sets/raw/main/ru-bundle/itdoginfo-inside-russia.mrs
    path: ./rules/blocked-ru.mrs
    interval: 86400
rules:
  - IP-CIDR,127.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,192.168.0.0/16,DIRECT,no-resolve
  - IP-CIDR,10.0.0.0/8,DIRECT,no-resolve
  - IP-CIDR,172.16.0.0/12,DIRECT,no-resolve
  - DOMAIN-SUFFIX,instagram.com,AUTO
  - DOMAIN-SUFFIX,cdninstagram.com,AUTO
  - DOMAIN-SUFFIX,facebook.com,AUTO
  - DOMAIN-SUFFIX,fbcdn.net,AUTO
  - DOMAIN-SUFFIX,chatgpt.com,AI
  - DOMAIN-SUFFIX,openai.com,AI
  - DOMAIN-SUFFIX,oaistatic.com,AI
  - DOMAIN-SUFFIX,oaiusercontent.com,AI
  - DOMAIN-SUFFIX,ai.com,AI
  - DOMAIN-SUFFIX,chat.com,AI
  - DOMAIN-SUFFIX,youtube.com,YouTube
  - DOMAIN-SUFFIX,youtu.be,YouTube
  - DOMAIN-SUFFIX,googlevideo.com,YouTube
  - DOMAIN-SUFFIX,ytimg.com,YouTube
  - DOMAIN-SUFFIX,youtubei.googleapis.com,YouTube
  - DOMAIN-SUFFIX,youtube-nocookie.com,YouTube
  - DOMAIN-SUFFIX,ggpht.com,YouTube
  - DOMAIN-KEYWORD,tracker,TORRENT
  - DOMAIN-KEYWORD,bittorrent,TORRENT
  - RULE-SET,blocked-ru,AUTO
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
cat > /usr/bin/gid <<'EOF'
#!/bin/sh
set -eu
cfg=/etc/gid-core/config.yaml
svc=/etc/init.d/gid-core
case "${1:-status}" in
 start|stop|restart|enable|disable) exec "$svc" "$1";;
 status) pidof gid-core; ip link show GID 2>/dev/null || true;;
 backup) umask 077; cp "$cfg" "$cfg.backup.$(date +%s)";;
 tun-off)
   sed -i '/^tun:/,/^dns:/s/^  enable: true$/  enable: false/' "$cfg"
   "$svc" restart;;
 tun-on)
   if ip link show GID >/dev/null 2>&1; then echo "GID TUN already active"; exit 0; fi
   if grep -A 1 '^tun:' "$cfg" | grep -q '^  enable: true'; then echo "TUN already configured; use gid tun-off first"; exit 1; fi
   [ -c /dev/net/tun ] || { echo "Install compatible kmod-tun first"; exit 1; }
   command -v nft >/dev/null
   ip link show br-lan >/dev/null
   # Only enable on a clean router; do not override existing policy routing.
   if ip rule show | grep -qvE '^(0:|32766:|32767:)'; then echo "Custom routing detected; refusing TUN"; exit 1; fi
   cp "$cfg" "$cfg.before-tun"
   sed -i '/^tun:/,+1c\
tun:\
  enable: true\
  device: GID\
  stack: mixed\
  auto-route: true\
  auto-redirect: true\
  auto-detect-interface: true\
  strict-route: false\
  include-interface: [br-lan]\
  dns-hijack: ["any:53", "tcp://any:53"]' "$cfg"
   if /usr/bin/gid-core -t -d /etc/gid-core -f "$cfg" && "$svc" restart; then
      sleep 3
      if ip link show GID >/dev/null 2>&1 && pidof gid-core >/dev/null; then
        echo "TUN active; test LAN immediately; rollback: gid tun-off"
        exit 0
      fi
   fi
   cp "$cfg.before-tun" "$cfg"
   "$svc" restart
   exit 1;;
 *) echo "gid start|stop|restart|enable|disable|status|backup|tun-on|tun-off"; exit 1;;
esac
EOF
chmod 755 /usr/bin/gid
trap 'rm -rf "$work"' EXIT
echo "GID INSTALLED (isolated proxy mode)"
echo "Test configured proxy: curl -x http://127.0.0.1:17891 --max-time 15 https://www.instagram.com/" 
echo "After proxy verification, enable LAN routing: gid tun-on"
echo "SSH tunnel: ssh -L 19091:127.0.0.1:19091 root@ROUTER_IP"
echo "Panel: http://127.0.0.1:19091/ui/"
echo "Read secret locally: grep '^secret:' /etc/gid-core/config.yaml"
