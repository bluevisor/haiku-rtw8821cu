# RTL8821CU Wi-Fi for Haiku

A driver for Realtek RTL8821CU USB Wi-Fi adapters (USB ID `0bda:c820`) on
[Haiku](https://www.haiku-os.org/).

It adds an `rtl8821c` backend to Haiku's `realtekwifi` driver, which is the
FreeBSD `rtwn` driver running on Haiku's compatibility layer. Neither FreeBSD
nor Haiku had support for this chip. The hardware sequences are translated
from the Linux `rtw88` driver, used here under its BSD-3-Clause option.

## Status

Work in progress, tested on a single device: a Celeron J4125 mini PC running
Haiku R1/beta6 x86_64 with an RTL8821C (cut E, RFE type 2, firmware 24.11.0).

Works:

- Scanning on 2.4 and 5 GHz
- WPA2 networks (encryption in software)
- 2.4 GHz: about 15 Mbit/s down
- 5 GHz: about 27 Mbit/s down, 13 Mbit/s up
- Leaving one network and joining another

Not done yet:

- 40 and 80 MHz channels (everything runs 20 MHz wide)
- Hardware encryption
- IQ calibration and thermal power tracking
- Bluetooth coexistence beyond the antenna setup
- Boards with other RFE types are untested

The driver still has its bring-up guards:

- It only claims the adapter while `/var/shared_memory/rtw8821cu-test`
  exists, so a crash can never keep the machine from booting.
- Without `/var/shared_memory/rtw8821cu-join` it never joins a network by
  itself. Joining one you pick works either way.
- Every register write goes to the system log.

## Layout

| Path | What |
|---|---|
| `driver/realtekwifi/` | The driver: Haiku's `realtekwifi` tree plus `dev/rtwn/rtl8821c/` |
| `patches/` | Optional patch for Haiku's Wi-Fi menus: one row per network name |
| `tools/` | Table generators, a usbmon decoder, and the build and test scripts |
| `recon/` | A register trace of the Linux driver starting up and scanning |
| `ref/` | The unmodified Haiku and Linux sources this was written against |

## Building

Copy `driver/realtekwifi` over
`src/add-ons/kernel/drivers/network/wlan/realtekwifi` in a Haiku R1/beta6
source tree and run `jam realtekwifi`. `tools/vm-build.sh` does this on a
build machine reached over ssh; the host names in the scripts are the
author's.

## Installing

1. Put the built driver at
   `/boot/system/non-packaged/add-ons/kernel/drivers/bin/realtekwifi8821c`
   and link it from `.../drivers/dev/net/realtekwifi8821c`. Under its own
   name it sits next to the stock `realtekwifi`, which does not claim this
   chip.
2. The firmware is not in this repository. Take `rtw88/rtw8821c_fw.bin` from
   [linux-firmware](https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git)
   and save it as
   `/boot/system/non-packaged/data/firmware/realtekwifi/rtwn-rtl8821cufw.ucode`.
3. `touch /var/shared_memory/rtw8821cu-test` before the driver loads.

`tools/stick-install.sh` and `tools/stick-test.sh` automate this for the
test machine.

## License

Each file carries its own license header. The new `rtl8821c` code is
BSD-3-Clause; the rest of `driver/realtekwifi` keeps the licenses it has in
Haiku and FreeBSD. `ref/rtw88-linux-6.12` is Linux code (GPL-2.0 OR
BSD-3-Clause) and `ref/haiku-beta6` is Haiku code, both unmodified and kept
only for reference.
