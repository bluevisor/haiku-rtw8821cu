#!/bin/sh
# Load the driver just built on the dev VM into the running Haiku stick and
# save the syslog of its start-up and first scan.
#
# Usage: tools/stick-test.sh <log file> [seconds to record, default 12]
#
# Haiku probes a driver when its binary appears, so the old one is removed
# first. The stick's syslog only holds about a minute (another driver floods
# it), so the log is collected in the same ssh command.
set -e
OUT=${1:?log file}
SECS=${2:-12}
VMBIN=src/haiku-wifi/haiku/generated.x86_64/objects/haiku/x86_64/release/add-ons/kernel/drivers/network/wlan/realtekwifi/realtekwifi
TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT

ssh -o ConnectTimeout=60 haiku-x64-dev "cat ~/$VMBIN" </dev/null > "$TMP"
test -s "$TMP"
scp -q "$TMP" haiku-stick:/tmp/rtw.new
ssh -o ConnectTimeout=8 haiku-stick "
D=/boot/system/non-packaged/add-ons/kernel/drivers
I=/dev/net/realtekwifi/0
touch /var/shared_memory/rtw8821cu-test
ifconfig \$I down 2>/dev/null
rm -f \$D/dev/net/realtekwifi8821c
sleep 2
rm -f \$D/bin/realtekwifi8821c
sleep 2
logger MARK-RESTART
cp /tmp/rtw.new \$D/bin/realtekwifi8821c
ln -s ../../bin/realtekwifi8821c \$D/dev/net/realtekwifi8821c
sleep $SECS
cat /var/log/syslog.1 /var/log/syslog | grep -a -v 'sdhci\|mmc_bus\|AUTH' | awk '/MARK-RESTART/{f=1} f'
" </dev/null > "$OUT"
echo "$(grep -c 'rtw W' "$OUT") register writes logged in $OUT"
