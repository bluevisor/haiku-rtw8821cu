#!/bin/sh
# Install the driver built on the dev VM, plus the chip's firmware, on the stick's Haiku.
# The stick must be running Haiku (`ssh haiku-stick`); from Linux get there with
#   ssh glk-linux-eth 'sudo efibootmgr -n 0004 && sudo systemctl reboot'
# The build goes to non-packaged under its own name (realtekwifi8821c): the stock
# realtekwifi stays in place and simply does not claim this chip.
set -e
cd "$(dirname "$0")/.."
VM=haiku-x64-dev
STICK=haiku-stick
OBJ=src/haiku-wifi/haiku/generated.x86_64/objects/haiku/x86_64/release/add-ons/kernel/drivers/network/wlan/realtekwifi/realtekwifi
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
ssh -o ConnectTimeout=60 $VM "cat ~/$OBJ" </dev/null > "$TMP/realtekwifi8821c"
[ -s "$TMP/realtekwifi8821c" ] || { echo "no driver binary on the VM"; exit 1; }
NP=/boot/system/non-packaged
ssh $STICK "mkdir -p $NP/add-ons/kernel/drivers/bin $NP/add-ons/kernel/drivers/dev/net $NP/data/firmware/realtekwifi; rm -f $NP/add-ons/kernel/drivers/dev/net/realtekwifi8821c" </dev/null
scp -q recon/rtw8821c_fw.bin $STICK:$NP/data/firmware/realtekwifi/rtwn-rtl8821cufw.ucode
scp -q "$TMP/realtekwifi8821c" $STICK:$NP/add-ons/kernel/drivers/bin/realtekwifi8821c
ssh $STICK "ln -sf ../../bin/realtekwifi8821c $NP/add-ons/kernel/drivers/dev/net/realtekwifi8821c; ls -la $NP/add-ons/kernel/drivers/bin/ $NP/data/firmware/realtekwifi/" </dev/null
