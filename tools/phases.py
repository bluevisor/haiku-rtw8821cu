#!/usr/bin/env python3
"""Summarize a decoded register trace (usbmon_decode.py output) into phases.

A phase is a run of accesses with no pause longer than GAP seconds. Each line shows
the time span, the number of reads/writes/bulk transfers, and the registers touched
most, named from rtw88's reg.h when a path to it is given.
Usage: phases.py trace.txt [reg.h ...] [--gap 0.05] [--skip 0x04e0]
"""
import re, sys, collections
args = sys.argv[1:]; gap = 0.05; skip = {0x04e0}; hdrs = []; trace = None
i = 0
while i < len(args):
    if args[i] == '--gap': gap = float(args[i+1]); i += 2
    elif args[i] == '--skip': skip = {int(x, 16) for x in args[i+1].split(',')}; i += 2
    elif trace is None: trace = args[i]; i += 1
    else: hdrs.append(args[i]); i += 1
names = {}
for h in hdrs:
    for m in re.finditer(r'#define\s+(REG_\w+)\s+0x([0-9a-fA-F]{2,4})\b', open(h).read()):
        names.setdefault(int(m.group(2), 16), m.group(1))
def flush(ph):
    if not ph: return
    r = sum(1 for e in ph if e[1][0] == 'R'); w = sum(1 for e in ph if e[1][0] == 'W')
    bo = sum(1 for e in ph if e[1] == 'BULK' and e[2] == 'OUT'); bi = sum(1 for e in ph if e[1] == 'BULK' and e[2] == 'IN')
    c = collections.Counter(e[3] for e in ph if e[3] is not None)
    top = ', '.join(f'{names.get(a, hex(a))}x{n}' for a, n in c.most_common(6))
    print(f'{ph[0][0]:9.3f}-{ph[-1][0]:9.3f}  R{r:<5} W{w:<5} out{bo:<4} in{bi:<4} {top}')
ph = []; last = None
for line in open(trace):
    f = line.split()
    if len(f) < 3: continue
    t = float(f[0]); kind = f[1]
    addr = int(f[2], 16) if kind[0] in 'RW' and f[2].startswith('0x') else None
    if addr in skip: continue
    if kind not in ('BULK',) and addr is None: continue
    if last is not None and t - last > gap: flush(ph); ph = []
    ph.append((t, kind, f[2], addr)); last = t
flush(ph)
