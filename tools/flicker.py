#!/usr/bin/env python3
"""Look for flicker: flicker.py folder frames [ntsc] [var=value ...]
Takes consecutive frames in VICE (one stop per frame, at the bottom interrupt) and checks that every line of the
picture is the line of the frame before, moved left by 0 or 1 pixel. Lists the lines that jump.
logic=96 stops the clock and the weather (RTS); whide+3=0 pokes the fourth byte."""
import re, socket, subprocess, sys, time
from collections import Counter
from pathlib import Path
from PIL import Image
R = Path(__file__).resolve().parent.parent
sym = {m[2]: int(m[1], 16) for m in re.finditer(r"al C:([0-9a-f]+) \.(\w+)", (R / "build/landscape.vs").read_text())}
folder, n = Path(sys.argv[1]).resolve(), int(sys.argv[2]); ntsc = "ntsc" in sys.argv
folder.mkdir(parents=True, exist_ok=True)
for f in folder.glob("f*.png"): f.unlink()
v = subprocess.Popen(["x64sc", "-default", "-console", "-warp", "+sound", "-remotemonitor", "-autostartprgmode", "1", *(["-ntsc"] if ntsc else []),
                      "-autostart", str(R / "build/landscape.prg")], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
PROMPT = re.compile(rb"\(C:\$[0-9a-f]{4}\) $")
def talk(s, line, wait=0.004):
    s.sendall(line.encode() + b"\n"); r = b""; end = time.time() + 5
    while time.time() < end:
        try: r += s.recv(65536)
        except socket.timeout:
            if PROMPT.search(r): break
    return r.decode("latin1")
def link(): s = socket.create_connection(("127.0.0.1", 6510), 5); s.settimeout(0.02); return s
try:
    time.sleep(4); s = link(); talk(s, "bank ram"); talk(s, f"> {sym['space_hit']:04x} 10"); s.sendall(b"x\n"); s.close(); time.sleep(1.5)
    s = link(); talk(s, "bank ram")
    for a in sys.argv[3:]:
        if "=" in a: k, x = a.split("="); k, _, o = k.partition("+"); talk(s, f"> {sym[k] + int(o or 0):04x} {int(x):02x}")
    s.sendall(b"x\n"); s.close(); time.sleep(1.5); s = link(); talk(s, f"break exec {sym['irq_a']:04x}")
    for i in range(n): talk(s, "x"); talk(s, f'screenshot "{folder}/f{i:04}.png" 2')
    talk(s, "bank ram"); print({k: re.findall(r">C:\w{4}  (\w\w)", talk(s, f"m {sym[k]:04x} {sym[k]:04x}"))[:1] for k in ("phase", "wwant", "wcount", "late", "late_irq", "maxa", "maxc")})
    s.sendall(b"quit\n")
finally:
    try: v.wait(3)
    except subprocess.TimeoutExpired: v.kill()
top = 23 if ntsc else 35                        # picture line of raster line 51
ims = [Image.open(f).convert("RGB") for f in sorted(folder.glob("f*.png"))]
bad = Counter(); where = {}
for i in range(1, len(ims)):
    for y in range(200):
        a = [ims[i-1].getpixel((x, top + y)) for x in range(41, 342)]; b = [ims[i].getpixel((x, top + y)) for x in range(41, 342)]
        d = min(sum(p != q for p, q in zip(a[k:], b)) for k in (0, 1))
        if d > 12: bad[y + 51] += 1; where.setdefault(y + 51, []).append((i, d))
print(len(ims), "frames, raster lines that jump:")
for y in sorted(bad): print(y, bad[y], where[y][:6])
