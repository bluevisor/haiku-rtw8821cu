#!/bin/sh
# Load the driver just built on the dev VM into the running Haiku stick and
# save the syslog of its start-up and first scan.
#
# Usage: tools/stick-test.sh <log file> [seconds to record, default 12] [join]
#
# Without "join" the driver only scans (it refuses to join any network).
# With it, Haiku may join: on its own an open network, or the one a
# later "ifconfig ... join" names. Use that only on a network you may use.
#
# Haiku probes a driver when its binary appears, so the old one is removed
# first. The stick's syslog only holds about a minute (another driver floods
# it), so the log is collected in the same ssh command.
set -e
OUT=${1:?log file}
SECS=${2:-12}
JOIN=${3:-}
VMBIN=src/haiku-wifi/haiku/generated.x86_64/objects/haiku/x86_64/release/add-ons/kernel/drivers/network/wlan/realtekwifi/realtekwifi
TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT

ssh -o ConnectTimeout=60 haiku-x64-dev "cat ~/$VMBIN" </dev/null > "$TMP"
test -s "$TMP"
scp -q "$TMP" haiku-stick:/tmp/rtw.new
ssh -o ConnectTimeout=8 haiku-stick "
D=/boot/system/non-packaged/add-ons/kernel/drivers
I=/dev/net/realtekwifi/0
# Every unload costs Haiku's driver layer one reference to the PCI bus
# module; the 11th swap after a boot ends in a kernel panic (ref count of
# B_KEEP_LOADED module bus_managers/pci/v1 dropped to 0). Stop before that.
N=\$(cat /var/shared_memory/rtw8821cu-swaps 2>/dev/null || echo 0)
if [ \$N -ge 8 ]; then echo 'TOO-MANY-SWAPS: reboot the stick first'; exit 0; fi
echo \$((N + 1)) > /var/shared_memory/rtw8821cu-swaps
touch /var/shared_memory/rtw8821cu-test
rm -f /var/shared_memory/rtw8821cu-join
[ \"$JOIN\" = join ] && touch /var/shared_memory/rtw8821cu-join
# A supplicant left from an earlier join keeps talking to the old interface.
W=\$(ps | awk '/wpa_supplicant/ {print \$(NF-3)}')
[ -n \"\$W\" ] && kill \$W
ifconfig \$I down 2>/dev/null
rm -f \$D/dev/net/realtekwifi8821c
sleep 2
rm -f \$D/bin/realtekwifi8821c
sleep 2
logger MARK-RESTART
cp /tmp/rtw.new \$D/bin/realtekwifi8821c
ln -s ../../bin/realtekwifi8821c \$D/dev/net/realtekwifi8821c
sleep 4
# Haiku keeps a removed interface as busy while any program still has a
# connection open over it, and then refuses to create it again.
ifconfig \$I >/dev/null 2>&1 || ifconfig \$I up 2>/dev/null || echo INTERFACE-STUCK
[ \"$JOIN\" = join ] || ifconfig \$I scan >/dev/null 2>&1
sleep $SECS
cat /var/log/syslog.1 /var/log/syslog | grep -a -v 'sdhci\|mmc_bus\|^AUTH' | awk '/MARK-RESTART/{f=1} f'
" </dev/null > "$OUT"
if grep -q TOO-MANY-SWAPS "$OUT"; then echo "refused: 8 driver swaps since boot, reboot the stick (it panics at 11)"; exit 3; fi
if grep -q INTERFACE-STUCK "$OUT"; then echo "stuck: Haiku still holds the old interface (a program has connections open over Wi-Fi); close it or reboot"; exit 4; fi
echo "$(grep -c 'rtw W' "$OUT") register writes logged in $OUT"
