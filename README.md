# RTL8821CU Wi-Fi for Haiku

A driver for Realtek RTL8821CU USB Wi-Fi adapters (USB ID `0bda:c820`) on
[Haiku](https://www.haiku-os.org/).

It adds an `rtl8821c` backend to Haiku's `realtekwifi` driver, which is the
FreeBSD `rtwn` driver running on Haiku's compatibility layer. Neither FreeBSD
nor Haiku had support for this chip. The hardware sequences are translated
from the Linux `rtw88` driver, used here under its BSD-3-Clause option.

## Where it lives now

Since December 2026 the driver is part of the author's Haiku patch stack,
[bluevisor/haiku](https://github.com/bluevisor/haiku) (branch `bluevisor`,
rebased onto each Haiku nightly). There the stock `realtekwifi` claims the
RTL8821CU at boot, the firmware ships in the `haiku` package, and the Haiku
problems below are fixed in Haiku's network layer instead of worked around
in the driver. To use it on Haiku x86_64 nightly, add the package source
and update:

    pkgman add-repo https://bluevisor.github.io/haiku/x86_64
    pkgman full-sync

This repository stays as the development history: the stand-alone driver
for R1/beta6, the register traces and the tools.

## Status

Work in progress, tested on a single device: a Celeron J4125 mini PC running
Haiku R1/beta6 x86_64 with an RTL8821C (cut E, RFE type 2, firmware 24.11.0).

Works:

- Scanning on 2.4 and 5 GHz
- WPA2 networks (encryption in software)
- 802.11ac on 5 GHz, 802.11n on 2.4 GHz, one spatial stream
- 20 and 40 MHz channels
- Leaving one network and joining another
- IQ calibration by the firmware before each authentication, as in Linux
- Signal strength that matches what Linux measures (see the quirks below)

Speed on 5 GHz: about 28 to 30 Mbit/s down and 46 up on a 20 MHz channel
at -70 dBm, about 45 down on a 40 MHz channel. On 2.4 GHz at 20 MHz: about
15 down.

Not done yet:

- 80 MHz channels are written, register for register like Linux, but
  have never met an 80 MHz access point. The same goes for 40 MHz with the
  primary channel in the upper half, and 40 MHz on 2.4 GHz.
- 2.4 GHz has not been joined again since the wide-channel change. The
  only access points in reach steer dual-band clients to 5 GHz (they
  rarely answer on 2.4 GHz, to Linux as well), so the forced test joins
  say little. The chip's registers on channel 1 equal those of the Linux
  driver; to be checked on a network without band steering.
- Hardware encryption
- Thermal power tracking, and recalibration when the chip warms up
- Bluetooth coexistence beyond the antenna setup
- Boards with other RFE types are untested

The driver still has its bring-up guards:

- It only claims the adapter while `/var/shared_memory/rtw8821cu-test`
  exists, so a crash can never keep the machine from booting.
- Without `/var/shared_memory/rtw8821cu-join` it never joins a network by
  itself. Joining one you pick works either way.
- Every register write goes to the system log.
- A file `/var/shared_memory/rtw8821cu-join-chan<N>` present when the
  driver loads hides every access point that is not on channel N, to pick
  the one a test joins.
- A file `/var/shared_memory/rtw8821cu-join-nowide` present when the
  driver loads leaves out 40/80 MHz and 802.11ac.

## Haiku quirks found on the way

The patch stack fixes all of these in Haiku itself except the sixth (the
busy interface), which is still open; the stand-alone driver works
around the first two.

- `wpa_supplicant` reads the interface's media word and writes it back.
  Haiku answers that read with the active media, so the write pins the
  interface to the band it happened to be tuned to (often 2.4 GHz only).
  Fix: Haiku's media ioctl turns a written-back active media into the
  configured one.
- net80211 drops a retransmitted frame whenever its sequence number is not
  above the last one recorded for the node. The comparison ignores the
  wrap at 4096 and the record can come from another access point, so about
  half of all retransmissions are dropped as duplicates. If the reply to
  an authentication or association request arrives only as a
  retransmission, the join times out. Fix: drop a retransmission only when
  its sequence and fragment numbers equal the last ones, as Linux does.
- Unloading a FreeBSD-derived driver lost one reference to the PCI bus
  module, so the 11th unload after a boot ended in a kernel panic. Fix:
  the PCI teardown forgets the module it released.
- On nightlies since hrev60013, unloading any FreeBSD-derived Wi-Fi driver
  panics (`mutex_destroy(): the lock ... is held by -32768`): the
  interface address lock was destroyed twice, and a second destroy now
  panics. Fix: destroy it once, when the interface is freed.
- rtwn hands net80211 the signal strength in whole dB above the noise
  floor, but net80211 counts in half dB: `ifconfig list` halves the value
  and the Wi-Fi menus draw it as 0 to 100. Every network read half as
  strong as it was (an access point at -70 dBm showed 12 dB above noise
  and a quarter of the bars). The driver now reports half dB.
- While any program still has a connection open over an interface, Haiku
  keeps the removed interface around as "busy" and refuses to create it
  again: `ifconfig ... up` fails with "General system error" after a
  driver reload.
- `ifconfig join` with a password could end in an invisible
  `wpa_supplicant` window ("Connect to a WiFi network") that blocks every
  later join. This is what looked like "joins stall after many driver
  reloads". The network server takes a network's security from the scan
  list; when the network isn't in it, the supplicant asks, password or
  not. And the list was empty when it should not have been: leaving a
  network empties it, but net80211 kept treating it as fresh for the next
  60 seconds and answered a scan request with "done" without scanning.
  Fix: an emptied scan list counts as stale, and `ifconfig join` scans
  for the network first.
- After a device's first close (`ifconfig down`), the kernel no longer
  counted later opens of it, so replacing the driver file while the
  interface was up again unloaded the driver under the network stack: a
  general protection fault in `compat_control`. Fix: a device keeps its
  link to the driver after a close.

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

## Installing on R1/beta6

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
