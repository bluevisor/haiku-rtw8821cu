#!/bin/sh
# Sync driver/realtekwifi into the Haiku tree on the dev VM and build it there.
# Usage: tools/vm-build.sh          (prints the tail of the build log; exit code = jam's)
# The VM's non-login ssh shell has no LIBRARY_PATH, which breaks jam's helper
# tools ("Cannot open file libintl.so.8"): always build through `bash -l`.
# The VM has GCC 15 (C23 by default), newer than what the r1beta6 tree was written
# for: ~/bin/gcc17 on the VM wraps it with -std=gnu17 -fpermissive.
set -e
cd "$(dirname "$0")/.."
VM=haiku-x64-dev
TREE=src/haiku-wifi/haiku
COPYFILE_DISABLE=1 tar -C driver -cf - realtekwifi | ssh -o ConnectTimeout=60 $VM "tar -C $TREE/src/add-ons/kernel/drivers/network/wlan -xf -"
ssh -o ConnectTimeout=60 $VM "bash -l -c 'cd ~/$TREE/generated.x86_64 && jam -q -j8 -sHAIKU_CC_x86_64=/boot/home/bin/gcc17 realtekwifi > ~/src/haiku-wifi/build.log 2>&1; echo BUILD-EXIT=\$? >> ~/src/haiku-wifi/build.log'" </dev/null
ssh -o ConnectTimeout=60 $VM "grep -E 'error|Error|warning: implicit|undefined reference|\\.\\.\\.failed|BUILD-EXIT' ~/src/haiku-wifi/build.log | head -40 | cut -c1-220" </dev/null
