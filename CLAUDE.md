# Endless landscape (repository uber_noise_c64, 2026-12-25)

Shared knowledge base (not in this repository, in French): `../BaseC64/`. On-screen texts, comments and notes are in **English**.

- `make` → `build/landscape.prg`; `make vice`, `make deploy` (C64 Ultimate), `make d64`. `random.asm` comes from Demo_C64 (SUPERFORMULA).
- `intro.asm`: first page (presentation, keys; in English), VIC bank 0. The first 40 columns are drawn while it is on screen;
  its interrupt keeps the music going until the landscape appears. RUN/STOP jumps back to `start`.
- **Every handler sets the next line, then clears `$D019`** (`sta`, not `inc`): a late one waits for the next frame, and a request raised meanwhile
  chained the interrupts for ever (main loop dead, keys ignored; seen on the real C64 only, after REST reads). Keys are read in the interrupt.
- `tools/gen_data.py` draws trees, houses, sprites, skies (→ `build/landscape_data.asm`); `display.asm` IRQs, scrolling, weather sprites;
  `terrain.asm` noise, mountains, hills, trees; `logic.asm` time of day, colours, weather; `music.asm` composer and player.
- Three bands (mountains 1/4, hills 1/2, ground 1 pixel per frame), each with its own `$D016` and its own charset used as a ring of 42 columns.
  **No overlap between bands**: the seams fall in lines of a single colour (mist, foot of the hills = background of the ground).
- **What is on screen never changes shape** (explicit request): new noise only comes in on the right. No visible loop either.
- `$D022/$D023` are shared by a whole band: they change when the biome boundary reaches the middle of the screen; the main colour is in colour RAM.
- `logic` runs once per frame counted by `seen`, never skipping one (skipping made events tied to `frame & 7` never happen).
- `raster.asm` is **cycle-exact** (lines 72-139 and 183-187): `Lock` locks on the beam, then every `$D021/$D016/$D018` write falls in the border.
  All 8 sprites stay enabled (hidden ones show the blank image 255, `whide`) so that the cycles stolen never change: **never touch `$D015` or a sprite's Y
  in these zones without counting again**. A write triggered by `cmp $D012` alone came one line late on badlines (the old flicker).
  Checked with `trace store d021` in the VICE monitor: cycles 56-63 or up to 12; at 54-55 a grey dot shows on the right. `Same` refuses
  a counted branch that crosses a page.
- Rain and snow: 7 columns of 48 pixels, 50 apart, X from 335 down to -16; rows follow one another every 42 lines (51, 93, 135, 177, 219), no gap.
  When it falls hard (`topw`) clouds and sun melt into the sky and give their sprites to the top row: `irq_b` has two timings, `dry` and `wet`.
- Sprite 5 is the bird (`bird` in `logic.asm`), multicolour with **fixed colours** (changing them looked odd), Y between 139 and 160 only;
  it goes from the left to three quarters of the screen and back (X 50 to 249, 41 s).
- `tools/flicker.py` and `tools/screenshots.py` are local test tools, not in the repository.
- `tools/flicker.py folder frames [ntsc] [var=value]` compares consecutive frames: a line listed many times flickers (once = a normal change of colour).
- Tests: `tools/screenshots.py folder n pause [ntsc]`; `late` and `late_irq` must stay 0; `maxa` < 82 at 60 Hz (< 131 at 50 Hz).
