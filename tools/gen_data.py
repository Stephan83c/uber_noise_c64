#!/usr/bin/env python3
"""Data of the landscape demo: gen_data.py output.asm  (trees, houses, sprites, skies, colour tables).
Tree pixels: 0 transparent, 1 dark, 2 second tone, 3 main colour (colour RAM), 4 opaque background,
5 window, 6 roof. Stored column by column, top to bottom."""
import math, random, sys
R = random.Random(64)
out = []
def emit(label, data):
    out.append(f"{label}:")
    data = list(data)
    for i in range(0, len(data), 24): out.append("  .byte " + ",".join(str(v) for v in data[i:i+24]))
B = [[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]]
imgs = []
def add(px, w, h, col): imgs.append((w, h, col, [px.get((x, y), 0) for x in range(w) for y in range(h)]))
def fir(h, w, snow, small):
    px, c = {}, w // 2
    trunk = max(2, h // 9); n = h - trunk; tier = max(3, h // 5)
    for y in range(n):
        lg = c * (y + 1) / n * (.62 + .38 * ((y % tier) / tier))
        for i in range(-int(lg + .5), int(lg + .5) + 1):
            if abs(i) > c: continue
            if snow:
                v = 1
                if (y % tier) < tier * .45 and i <= lg * .5 or y < 2: v = 3 if i <= 0 else 2
                elif R.random() < .07: v = 3
            elif small: v = 1 if i > 0 or (y % tier) == 0 else 3
            else: v = 3 if i < 0 and B[y & 3][i & 3] < 12 else 1 if i > lg * .35 or (y % tier) == 0 else 4
            px[c + i, y] = v
    for y in range(n, h): px[c, y] = 1
    add(px, w, h, 16)
def leafy(h, w, autumn, small):
    px, c = {}, w / 2
    for y in range(h // 2, h):
        px[w // 2, y] = 1
        if not small: px[w // 2 - 1, y] = 1
    r = w * .62
    balls = [(R.uniform(-.42, .42) * w, h * .36 + R.uniform(-.17, .17) * h, R.uniform(.55, .85) * r) for _ in range(7)]
    for y in range(int(h * .74)):
        for x in range(w):
            m = min(((x + .5 - c - a) * 2) ** 2 + (y - b) ** 2 - (q * (1 + R.uniform(-.1, .1))) ** 2 for a, b, q in balls)
            if m >= 0: continue
            o = ((x - c) * 2 + (y - h * .36) * 1.2) / (w * .9) + R.uniform(-.4, .4)
            if small: v = 3 if o < .35 else 1 if not autumn else 2
            elif autumn: v = 3 if o < .1 else 2 if o < .75 else 1
            else: v = 3 if o < .3 else 2 if o < .85 else 1
            px[x, y] = v
    add(px, w, h, 17 if autumn else 16)
def cactus(h, small):
    px = {}
    if small:
        for y in range(h): px[1, y] = 1
        px[0, h // 2] = px[2, h // 3] = 1; add(px, 3, h, 16); return
    def arm(x, y0, y1):
        for y in range(y0, y1): px[x, y] = 3; px[x + 1, y] = 3 if y % 3 else 1
    arm(4, 0, h); a, b = h // 4 + R.randrange(3), h // 6 + R.randrange(4)
    arm(0, a, a + h // 4); arm(8, b, b + h // 4)
    for x in (2, 3): px[x, a + h // 4 - 1] = 3
    for x in (6, 7): px[x, b + h // 4 - 1] = 3
    for (x, y) in list(px):
        if y >= h - 9: px[x, y] = 1
    add(px, 10, h, 5)
def house(snow):
    px = {}                                   # 16 x 32, aligned on the cells: roof rows 0-15, walls 16-31
    for y in range(6, 16):
        for x in range(max(0, 8 - (y - 5)), min(16, 8 + (y - 5))): px[x, y] = 6 if (y + (x >> 2)) % 4 or snow else 1
    for y in range(0, 9): px[11, y] = px[12, y] = 1
    for y in range(16, 32):
        for x in range(1, 15): px[x, y] = 1 if y % 4 or x > 9 else 4
    for y in range(18, 23):
        for x in (3, 4, 5, 6, 10, 11): px[x, y] = 5
    for y in (18, 19, 20, 21, 22): px[4 if y & 1 else 5, y] = 5
    add(px, 16, 32, 16)
for small in (0, 1):                          # order: snow, forest, meadow, autumn, desert; 3 pictures each
    for h, w in (((32, 15), (27, 13), (22, 11)) if not small else ((14, 7), (11, 5), (9, 5))): fir(h, w, True, small)
    for h, w in (((32, 13), (28, 13), (22, 9)) if not small else ((15, 5), (12, 5), (9, 5))): fir(h, w, False, small)
    for h, w in (((30, 17), (26, 15), (21, 13)) if not small else ((12, 7), (10, 7), (8, 5))): leafy(h, w, False, small)
    for h, w in (((30, 17), (25, 13), (21, 13)) if not small else ((12, 7), (10, 7), (8, 5))): leafy(h, w, True, small)
    for h in ((28, 23, 19) if not small else (9, 7, 6)): cactus(h, small)
house(False); house(True)
out.append('.pc = $8000 "Trees"')
for i, (w, h, c, d) in enumerate(imgs): emit(f"img{i}", d)
out.append("imgl: .byte " + ",".join(f"<img{i}" for i in range(len(imgs))))
out.append("imgh: .byte " + ",".join(f">img{i}" for i in range(len(imgs))))
emit("imgw", [i[0] for i in imgs]); emit("imgt", [i[1] for i in imgs]); emit("imgc", [i[2] for i in imgs])

# ---- skies: background colour of every raster line. Same colour on a badline and on the next line.
def sky(cols, ends, w=9):                     # bands of colour, each border mixed over w lines
    t = [cols[0]] * 256
    for y in range(64, 256):
        k = sum(y >= e for e in ends); t[y] = cols[k]
        for i, e in enumerate(ends):
            if 0 <= y - e < w: t[y] = cols[i + ("001010111"[(y - e) * 9 // w] == "1")]
    for y in range(64, 73): t[y] = cols[0]
    for y in range(133, 256): t[y] = cols[-1]
    for y in range(73, 77): t[y] = t[72]      # the interrupt locks on the beam
    for y in range(83, 94): t[y] = t[83]      # sprites and $D016 are changed there
    for y in range(67, 139, 8): t[y + 1] = t[y]
    return t
SKY = [sky([14, 3, 15], [93, 118]),            # day
       sky([6, 4, 8, 10], [74, 93, 111]),      # dusk
       sky([0, 6], [95]),                      # night
       sky([6, 4, 14, 10], [74, 93, 111]),     # dawn
       sky([12, 15], [94]),                    # the same, overcast
       sky([11, 4, 10], [74, 110]),
       sky([0, 11, 6], [74, 111]),
       sky([11, 12, 10], [74, 110])]
out.append(".align $100")
for i, s in enumerate(SKY): emit(f"sky{i}", s)
order = sorted(range(75), key=lambda n: int(f"{n:07b}"[::-1], 2))
emit("sky_order", [64 + n for n in order])

# ---- texture of the two bottom rows of the ground, for each biome: (lit, shade, density)
for b, (lit, sh, d) in enumerate([(3,2,5),(3,0,6),(3,2,4),(2,0,6),(3,2,5)]):
    t = []
    for y in range(16):
        v = 0
        for x in range(4): v = v * 4 + (sh if B[y & 3][x] < d + y // 4 else lit)
        t.append(v)
    emit(f"tex{b}", t)

# ---- sprites
def sprite(f): return [sum((1 << (7 - b)) for b in range(8) if f(x * 8 + b, y)) for y in range(21) for x in range(3)] + [0]
out.append("trees_end:")
out.append('.pc = $5c00 "Sprites"')
for n in range(2):
    bs = [(R.uniform(5, 19), R.uniform(8, 14), R.uniform(3.5, 6)) for _ in range(6)] + [(4, 14, 3), (20, 14, 3)]
    emit(f"spr_cloud{n}", sprite(lambda x, y: y < 17 and any(((x - a) * 1.3) ** 2 + (y - b) ** 2 < q * q for a, b, q in bs)))
emit("spr_sun", sprite(lambda x, y: (x - 11.5) ** 2 + (y - 10) ** 2 < 82))
emit("spr_moon", sprite(lambda x, y: (x - 11.5) ** 2 + (y - 10) ** 2 < 64 and (x - 15.5) ** 2 + (y - 8) ** 2 > 56))
fl = [(2, 1), (9, 5), (17, 3), (21, 11), (5, 13), (13, 16), (19, 18)]
for p in range(21): emit(f"spr_snow{p}", sprite(lambda x, y: any(x == a and y == (b + p) % 21 for a, b in fl)))
rn = [(3, 2), (11, 8), (19, 14), (7, 17), (15, 0), (22, 6), (1, 12)]
for p in range(21): emit(f"spr_rain{p}", sprite(lambda x, y: any(x == a and (y - b - p) % 21 < 4 for a, b in rn)))
# bird seen from the side, flying to the right: 6 positions of the wings. W white, D dark (wing tips, belly), O orange (beak).
# Its colours never change; the dark edges keep it visible on a light haze
BODY = {8: "........WW..", 9: "WW.WWWWWWDOO", 10: ".WWWWWWWWWO.", 11: "..DWWWWWDD..", 12: "....DDDD...."}
WINGS = [
    {1: ".DD.........", 2: "..DD........", 3: "..DWW.......", 4: "...WWW......", 5: "...DWWW.....", 6: "....WWWW....", 7: "....DWWW....", 8: ".....DWWWW.."},
    {4: "DDD.........", 5: ".DDWW.......", 6: "..DWWWW.....", 7: "...DWWWW....", 8: "....DDWWWW.."},
    {6: "DDD.........", 7: ".DDWWWW.....", 8: "...DDWWWWW.."},
    {10: ".WWWDDDWWWO.", 11: "..DWWWWDDD..", 12: ".DDWWWDDD...", 13: "DDDDD......."},
    {10: ".WWWDDDWWWO.", 11: "..DDWWWDDD..", 12: "...DWWWDD...", 13: "...DWWW.....", 14: "..DWWW......", 15: "..DWW.......", 16: ".DDW........", 17: ".DD........."},
    {10: ".WWWDDDWWWO.", 11: "..DWWWWDDD..", 12: "..DWWWDDD...", 13: ".DDWW.......", 14: "DDD........."}]
for n, w in enumerate(WINGS):
    rows = [{**BODY, **w}.get(y, "." * 12) for y in range(21)]
    emit(f"spr_bird{n}", [sum(".DWO".index(r[x * 4 + i]) << (6 - 2 * i) for i in range(4)) for r in rows for x in range(3)] + [0])
out.append('.pc = $2e00 "Sprites of the first page"')
def house_px(x, y):
    if y < 10: return abs(x - 11.5) <= y * 1.15 + 1 or (16 <= x <= 18 and y > 1)
    return 2 <= x <= 21 and not (12 <= y <= 16 and (5 <= x <= 9 and x != 7 or 14 <= x <= 18 and x != 16))
emit("spr_house", sprite(house_px))
emit("spr_window", sprite(lambda x, y: 11 <= y <= 17 and 4 <= x <= 19))
emit("spr_fir", sprite(lambda x, y: abs(x - 11.5) <= (1.5 if y > 18 else (y + 1) * .3 + (y % 5) * 1.1)))
emit("spr_sun2", sprite(lambda x, y: (x - 11.5) ** 2 + (y - 10) ** 2 < 100))
open(sys.argv[1], "w").write("\n".join(out) + "\n")
print("trees:", len(imgs), "pictures,", sum(len(i[3]) for i in imgs), "bytes")
