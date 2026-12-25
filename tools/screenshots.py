#!/usr/bin/env python3
"""Landscape demo in VICE without a window: screenshots.py folder count pause_s [ntsc] [var=value ...]
Takes screenshots and reads back the test counters. var=value (decimal) is written once at the start."""
import re, socket, subprocess, sys, time
from pathlib import Path
R = Path(__file__).resolve().parent.parent
sym = {m[2]: int(m[1], 16) for m in re.finditer(r"al C:([0-9a-f]+) \.(\w+)", (R / "build/landscape.vs").read_text())}
PROMPT = re.compile(rb"\(C:\$[0-9a-f]{4}\) $")
def cmd(*lines):
    s = socket.create_connection(("127.0.0.1", 6510), 5); s.settimeout(0.12)
    output = b""
    for l in lines:
        s.sendall(l.encode() + b"\n"); reply, deadline = b"", time.time() + 3
        while time.time() < deadline:
            try: reply += s.recv(65536)
            except socket.timeout:
                if PROMPT.search(reply): break       # prompt, then silence
        output += reply
    s.sendall(b"x\n"); time.sleep(0.05); s.close()
    return output.decode("latin1")
def parse(txt):
    ram = {}
    for a, rest in re.findall(r">C:([0-9a-f]{4})  ((?:[0-9a-f]{2} +)+)", txt):
        for i, v in enumerate(rest.split()): ram[int(a, 16) + i] = int(v, 16)
    return ram
folder, n, pause = Path(sys.argv[1]).resolve(), int(sys.argv[2]), float(sys.argv[3])
folder.mkdir(parents=True, exist_ok=True)
v = subprocess.Popen(["x64sc", "-default", "-console", "-warp", "+sound", "-remotemonitor", "-autostartprgmode", "1",
                      *(["-ntsc"] if "ntsc" in sys.argv else []), "-autostart", str(R / "build/landscape.prg")], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
try:
    time.sleep(4)
    cmd(f'screenshot "{folder}/page.png" 2')          # first page
    cmd("bank io", "> dc01 00", "> dc03 10"); time.sleep(.3)   # SPACE held down, then released
    cmd("bank io", "> dc03 00"); time.sleep(1)
    for a in sys.argv[4:]:
        if "=" in a: k, x = a.split("="); cmd(f"> {sym[k]:04x} {int(x):02x}")
    for i in range(n):
        ram = parse(cmd("bank ram", f"m {sym['VARS']:04x} {sym['VARSEND']:04x}"))
        cmd(f'screenshot "{folder}/v{i:02}.png" 2')
        names = ["phase", "wwant", "wcount", "late", "late_irq", "maxa", "maxc", "mbar", "mloop"]
        print(i, {x: ram.get(sym[x]) for x in names}, "biomes", [ram.get(sym["biome"] + k) for k in range(3)],
              "ready", [ram.get(sym["ready"] + k) for k in range(3)], flush=True)
        time.sleep(pause)
finally:
    try: cmd("quit")
    except OSError: pass
    try: v.wait(3)
    except subprocess.TimeoutExpired: v.kill()
