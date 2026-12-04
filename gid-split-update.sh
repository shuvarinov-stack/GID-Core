#!/bin/sh
set -eu
umask 077
cfg=/etc/gid-core/config.yaml
home=/etc/gid-core
svc=/etc/init.d/gid-core
bin=/usr/bin/gid-core
backup=$home/config.before-split.yaml
[ "$(id -u)" = 0 ] && [ -f "$cfg" ] && [ -x "$svc" ] && [ -x "$bin" ] || { echo "Existing GID required"; exit 1; }
[ ! -L "$cfg" ] || { echo "Symlink config unsupported"; exit 1; }
if [ "${1:-}" = rollback ]; then
  [ -f "$backup" ] || exit 1
  cp "$backup" "$cfg.rollback"
  mv "$cfg.rollback" "$cfg"
  "$svc" restart
  echo "Previous configuration restored"
  exit
fi
[ ! -e "$backup" ] || { echo "Backup exists; refusing repeat migration"; exit 1; }
pidof gid-core >/dev/null || { echo "GID not running"; exit 1; }
tmp=$(mktemp -d "$home/.split.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
# Scan before writing; reject unfamiliar YAML rather than guessing.
awk '
 /^rule-providers:/ { if ($0 !~ /^rule-providers:[[:space:]]*$/) bad=1; p++ }
 /^rules:/ { if ($0 !~ /^rules:[[:space:]]*$/) bad=1; r++; inrules=1; next }
 /^[^[:space:]#]/ { inrules=0 }
 /gid-blocked-ru/ { bad=1 }
 inrules && /^[[:space:]]*-[[:space:]]*MATCH,/ { if ($0 !~ /^[[:space:]]*-[[:space:]]*MATCH,(AUTO|GLOBAL|DIRECT)[[:space:]]*$/) bad=1; m++; after=1; next }
 inrules && after && /^[[:space:]]*-/ { bad=1 }
 inrules && NF && $0 !~ /^[[:space:]]*(#|-)/ { bad=1 }
 END { if (bad || r!=1 || p>1 || m!=1) exit 1 }
' "$cfg" || { echo "Unsupported rules layout; no changes made"; exit 1; }
awk '
function provider() {
 print "  gid-blocked-ru:"
 print "    type: http"
 print "    behavior: domain"
 print "    format: mrs"
 print "    url: https://github.com/legiz-ru/mihomo-rule-sets/raw/main/ru-bundle/rule.mrs"
 print "    path: ./rules/gid-blocked-ru.mrs"
 print "    interval: 86400"
}
function extras() {
 print "  - DOMAIN-SUFFIX,instagram.com,AUTO"
 print "  - DOMAIN-SUFFIX,cdninstagram.com,AUTO"
 print "  - DOMAIN-SUFFIX,facebook.com,AUTO"
 print "  - DOMAIN-SUFFIX,fbcdn.net,AUTO"
 print "  - RULE-SET,gid-blocked-ru,AUTO"
}
NR==FNR { if ($0 ~ /^rule-providers:/) p=1; next }
 /^rule-providers:/ { print; provider(); next }
 /^rules:/ { if (!p) { print "rule-providers:"; provider() } print; inrules=1; next }
 /^[^[:space:]#]/ { inrules=0 }
 inrules && /^[[:space:]]*-[[:space:]]*DOMAIN-SUFFIX,(ru|xn--p1ai|рф),DIRECT[[:space:]]*$/ { next }
 inrules && /^[[:space:]]*-[[:space:]]*MATCH,/ { extras(); print "  - MATCH,DIRECT"; next }
 { print }
' "$cfg" "$cfg" > "$tmp/config.yaml"
mkdir -p "$home/rules"
# Fetch initial list before restarting; leave current config untouched on failure.
[ ! -e "$home/rules/gid-blocked-ru.mrs" ] || exit 1
wget -O "$tmp/list.mrs" https://github.com/legiz-ru/mihomo-rule-sets/raw/main/ru-bundle/rule.mrs
[ -s "$tmp/list.mrs" ]
mv "$tmp/list.mrs" "$home/rules/gid-blocked-ru.mrs"
if ! "$bin" -t -d "$home" -f "$tmp/config.yaml" > "$tmp/check.log" 2>&1; then
 rm -f "$home/rules/gid-blocked-ru.mrs"
 echo "Configuration check failed; original untouched (log may contain secrets)"
 exit 1
fi
cp -p "$cfg" "$backup"
chmod 600 "$backup"
echo "Prepared and validated. Enter APPLY to restart GID; anything else cancels."
IFS= read -r answer
if [ "$answer" != APPLY ]; then rm -f "$backup" "$home/rules/gid-blocked-ru.mrs"; exit 0; fi
# Detached rollback timer: explicit confirmation required after testing LAN.
# BusyBox setsid is required, so do not apply without it.
command -v setsid >/dev/null || { echo "setsid missing; no restart"; rm -f "$backup" "$home/rules/gid-blocked-ru.mrs"; exit 1; }
marker="$home/.split-pending"
[ ! -e "$marker" ] || exit 1
touch "$marker"
cat > "$tmp/watch.sh" <<'WATCH'
#!/bin/sh
sleep 120
if [ -f /etc/gid-core/.split-pending ]; then
 cp /etc/gid-core/config.before-split.yaml /etc/gid-core/config.yaml.restore &&
 mv /etc/gid-core/config.yaml.restore /etc/gid-core/config.yaml &&
 /etc/init.d/gid-core restart
 rm -f /etc/gid-core/.split-pending
fi
WATCH
# Copy watchdog outside temporary directory; it survives disconnect.
cp "$tmp/watch.sh" "$home/.split-watch.sh"
setsid sh "$home/.split-watch.sh" </dev/null >/dev/null 2>&1 &
mv "$tmp/config.yaml" "$cfg"
if ! "$svc" restart; then cp "$backup" "$cfg"; "$svc" restart; exit 1; fi
sleep 3
if ! pidof gid-core >/dev/null; then cp "$backup" "$cfg"; "$svc" restart; exit 1; fi
echo "Test Internet on phone now. If working, run: rm -f /etc/gid-core/.split-pending"
echo "Otherwise automatic rollback in 120 seconds. Manual rollback: sh /tmp/gid-split-update.sh rollback"
