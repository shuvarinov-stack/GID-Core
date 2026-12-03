#!/bin/sh
# Experimental standalone test install; no firewall, network or DNS changes.
set -eu
[ "$(id -u)" = 0 ] || { echo "Run as root"; exit 1; }
[ -f /etc/openwrt_release ] && [ -x /sbin/procd ] || { echo "OpenWrt required"; exit 1; }
cd "$(dirname "$0")"
case "$(uname -m)" in
  aarch64|arm64) arch=arm64 ;;
  x86_64) arch=amd64 ;;
  *) echo "Unsupported CPU: $(uname -m)"; exit 1 ;;
esac
for f in /usr/bin/git-core /etc/git-core /etc/init.d/git-core; do
    [ ! -e "$f" ] && [ ! -L "$f" ] || { echo "Already exists: $f (no overwrite)"; exit 1; }
done
[ -f "git-core-linux-$arch" ] && [ -f SHA256SUMS ] || { echo "Missing binary/checksums"; exit 1; }
[ -f git-core.init ] && [ -f dashboard/index.html ] && [ -f dashboard/style.css ] && [ -f dashboard/app.js ] || { echo "Missing bundle files"; exit 1; }
# Check each required file against the checksums in the private CI bundle.
for f in "git-core-linux-$arch" git-core.init dashboard/index.html dashboard/style.css dashboard/app.js install-openwrt.sh; do
    awk -v file="$f" '$2 == file { print }' SHA256SUMS | grep . > /tmp/git-core-check.$$ || { rm -f /tmp/git-core-check.$$; echo "Missing checksum: $f"; exit 1; }
    sha256sum -c /tmp/git-core-check.$$ || { rm -f /tmp/git-core-check.$$; exit 1; }
    rm -f /tmp/git-core-check.$$
done
# Conservative free-space check before copying binary.
need=$(wc -c < "git-core-linux-$arch")
need=$((need / 1024 + 4096))
free=$(df -k /usr/bin | awk 'END {print $4}')
[ "$free" -ge "$need" ] || { echo "Not enough free storage"; exit 1; }
if command -v netstat >/dev/null 2>&1; then
    if netstat -lnt 2>/dev/null | grep -Eq ':(17890|19090)[[:space:]]'; then echo "Test ports busy"; exit 1; fi
fi
umask 077
secret=$(od -An -N32 -tx1 /dev/urandom | tr -d ' \n')
[ "${#secret}" -eq 64 ] || { echo "Random secret generation failed"; exit 1; }
mkdir /etc/git-core
trap 'rc=$?; if [ "$rc" -ne 0 ]; then rm -f /usr/bin/git-core /etc/init.d/git-core; rm -rf /etc/git-core; fi' EXIT
cp "git-core-linux-$arch" /usr/bin/git-core
chmod 755 /usr/bin/git-core
mkdir /etc/git-core/ui
cp dashboard/index.html dashboard/style.css dashboard/app.js /etc/git-core/ui/
cat > /etc/git-core/config.yaml <<EOF
mixed-port: 17890
allow-lan: false
bind-address: 127.0.0.1
mode: rule
log-level: warning
ipv6: false
external-controller: 127.0.0.1:19090
external-ui: ui
secret: "$secret"
external-controller-cors:
  allow-origins: ["http://127.0.0.1:19090"]
  allow-private-network: false
rules:
  - MATCH,DIRECT
EOF
/usr/bin/git-core -t -d /etc/git-core -f /etc/git-core/config.yaml
cp git-core.init /etc/init.d/git-core
chmod 755 /etc/init.d/git-core
trap - EXIT
echo "Installed GIT test core. Not started or enabled."
echo "Start manually: /etc/init.d/git-core start"
echo "Read API secret locally: grep '^secret:' /etc/git-core/config.yaml"
echo "Open SSH tunnel to port 19090; visit http://127.0.0.1:19090/ui/"
