#!/bin/sh
# Ask the stick's Haiku to join a WPA network with the loaded driver and
# save the syslog of the attempt.
#
# Usage: printf '%s\n%s\n' "$SSID" "$PASSWORD" | tools/stick-join.sh <log file> [seconds, default 30]
#
# The name and password come on stdin so they stay out of command lines
# and shell history. The network name is replaced by <SSID> in the log
# and in what is printed. Afterwards run tools/stick-join.sh with "leave"
# as the log file to drop the connection and forget the saved network.
set -e
OUT=${1:?log file, or "leave"}
SECS=${2:-30}
I=/dev/net/realtekwifi/0

if [ "$OUT" = leave ]; then
	ssh -o ConnectTimeout=8 haiku-stick "
N=\$(ifconfig $I | sed -n 's/^.*Network: \\(.*\\), Address: .*\$/\\1/p')
[ -n \"\$N\" ] && ifconfig $I leave \"\$N\" 2>&1 | head -2
rm -f /boot/home/config/settings/system/keystore/* 2>/dev/null
rm -f /boot/home/config/settings/network/wireless_networks 2>/dev/null
ifconfig $I 2>&1 | grep -c 'Network:'
" </dev/null
	exit 0
fi

IFS= read -r SSID
IFS= read -r PASS
test -n "$SSID" && test -n "$PASS"

printf '%s\n%s\n' "$SSID" "$PASS" | ssh -o ConnectTimeout=8 haiku-stick "
IFS= read -r S
IFS= read -r P
logger MARK-JOIN
ifconfig $I join \"\$S\" \"\$P\" 2>&1 | head -5
sleep $SECS
echo ==== status
ifconfig $I 2>&1
echo ==== syslog
cat /var/log/syslog.1 /var/log/syslog | grep -a -v 'sdhci\|mmc_bus\|^AUTH' | awk '/MARK-JOIN/{f=1} f'
" | SSID="$SSID" python3 -c '
import os, sys
data = sys.stdin.buffer.read().replace(os.environ["SSID"].encode(), b"<SSID>")
sys.stdout.buffer.write(data)' > "$OUT"
sed -n '1,/^==== syslog/p' "$OUT" | grep -v 'Receive:\|Transmit:\|Collisions' | head -20
