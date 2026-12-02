#!/usr/bin/env python3
"""Compare the driver's register writes with the Linux recording.

  trace_diff.py <haiku syslog> [linux trace] [--from T] [--all]

The driver (r21cu_trace = 1) logs each write as "rtw W8  0x001c = 0x00", the
same form tools/usbmon_decode.py gives for the Linux usbmon capture. Writes to
the USB section register (0x04e0) and the efuse control register (0x0030) are
left out on both sides. By default the Linux side starts at its second power-on
(interface start, 3 s into the capture), which is what the driver's init does.
"""
import difflib, re, sys

SKIP = {0x04e0, 0x0030, 0x0031, 0x0032, 0x0033}
REPEAT = re.compile(r'Last message repeated (\d+) time')
W = re.compile(r'\bW(8|16|32)\s+0x([0-9a-f]{4}) = 0x([0-9a-f]+)')

def writes(path, start=None, tagged=False):
    out = []
    last_was_write = False
    for line in open(path, errors='replace'):
        # syslog folds identical consecutive lines into one "repeated" line
        r = REPEAT.search(line)
        if tagged and r and out and last_was_write:
            out.extend([out[-1]] * int(r.group(1)))
            continue
        last_was_write = 'rtw W' in line
        if tagged and not last_was_write:
            continue
        if start is not None:
            try:
                if float(line.split()[0]) < start:
                    continue
            except (ValueError, IndexError):
                continue
        m = W.search(line)
        if m and int(m.group(2), 16) not in SKIP:
            out.append('W%-2s 0x%s = 0x%s' % m.groups())
    return out

def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    start = 3.0
    if '--from' in sys.argv:
        start = float(sys.argv[sys.argv.index('--from') + 1])
        args.remove(sys.argv[sys.argv.index('--from') + 1])
    ours = writes(args[0], tagged=True)
    theirs = writes(args[1] if len(args) > 1 else 'recon/8821cu-init-scan.trace.txt', start)
    theirs = theirs[:len(ours) + 200]
    sm = difflib.SequenceMatcher(None, ours, theirs, autojunk=False)
    same = sum(b.size for b in sm.get_matching_blocks())
    print('driver: %d writes, %d in the same order as Linux' % (len(ours), same))
    shown = 0
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == 'equal':
            continue
        if j1 >= len(ours) + 50 and i1 == i2:
            break   # Linux simply goes on after our last write
        print('--- after driver write #%d (%s)' % (i1, ours[i1 - 1] if i1 else 'start'))
        for l in ours[i1:i2][:12]:
            print('  driver only: ' + l)
        for l in theirs[j1:j2][:12]:
            print('  linux only:  ' + l)
        shown += 1
        if shown >= 40 and '--all' not in sys.argv:
            print('... more differences (use --all)')
            break

if __name__ == '__main__':
    main()
