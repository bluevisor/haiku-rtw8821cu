#!/usr/bin/env python3
"""Turn a usbmon pcap (tcpdump -i usbmonN -s 0) of an rtw88 USB chip into a register-access log.

Realtek register I/O is a vendor control transfer: bRequest 5, wValue = address,
0x40 = write (data in the submit), 0xC0 = read (data in the completion).
Bulk transfers (firmware pages, H2C packets, 802.11 frames) are listed with their first bytes.
Usage: usbmon_decode.py capture.pcap [devnum] > trace.txt
"""
import os
import struct, sys

def packets(path):
    f = open(path, 'rb')
    magic = f.read(4)
    endian = '<' if magic in (b'\xd4\xc3\xb2\xa1', b'\x4d\x3c\xb2\xa1') else '>'
    _, _, _, _, _, linktype = struct.unpack(endian + 'HHiIII', f.read(20))
    assert linktype == 220, f'expected DLT_USB_LINUX_MMAPPED (220), got {linktype}'
    while True:
        h = f.read(16)
        if len(h) < 16: return
        _, _, caplen, _ = struct.unpack(endian + 'IIII', h)
        yield f.read(caplen)

def main():
    path = sys.argv[1]
    want_dev = int(sys.argv[2]) if len(sys.argv) > 2 else None
    pending = {}   # urb id -> (addr, len) for reads
    t0 = None
    for p in packets(path):
        (uid, typ, xfer, ep, dev, bus, flag_setup, flag_data, sec, usec, status,
         urb_len, data_len) = struct.unpack('<QBBBBHBBqiiII', p[:40])
        setup = p[40:48]; data = p[64:64 + data_len]
        if want_dev is not None and dev != want_dev: continue
        t = sec + usec / 1e6
        if t0 is None: t0 = t
        ts = f'{t - t0:9.4f}'
        typ = chr(typ); is_in = bool(ep & 0x80); epn = ep & 0x7f
        if xfer == 2:  # control
            if typ == 'S' and flag_setup == 0:
                bm, req, val, idx, ln = struct.unpack('<BBHHH', setup)
                if req == 5 and bm == 0x40:
                    v = int.from_bytes(data, 'little') if len(data) <= 4 else None
                    if v is not None:
                        print(f'{ts} W{len(data)*8:<2} 0x{val:04x} = 0x{v:0{len(data)*2}x}')
                    else:
                        print(f'{ts} WN  0x{val:04x} len {len(data)}: {data[:32].hex()}')
                elif req == 5 and bm == 0xc0:
                    pending[uid] = (val, ln)
                else:
                    print(f'{ts} CTRL bm=0x{bm:02x} req=0x{req:02x} val=0x{val:04x} idx=0x{idx:04x} len={ln} {data[:16].hex()}')
            elif typ == 'C' and uid in pending:
                addr, ln = pending.pop(uid)
                v = int.from_bytes(data, 'little')
                print(f'{ts} R{ln*8:<2} 0x{addr:04x} -> 0x{v:0{ln*2}x}' + ('' if status == 0 else f' status {status}'))
        elif xfer == 3:  # bulk
            if (typ == 'S' and not is_in) or (typ == 'C' and is_in and data_len):
                d = 'IN ' if is_in else 'OUT'
                print(f'{ts} BULK {d} ep{epn} len {data_len}: {data[:int(os.environ.get("BULK_BYTES", "48"))].hex()}')
        elif xfer == 1 and typ == 'C' and data_len:
            print(f'{ts} INTR IN ep{epn} len {data_len}: {data[:16].hex()}')

main()
