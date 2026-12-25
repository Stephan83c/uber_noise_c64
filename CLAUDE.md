# Endless landscape (repository uber_noise_c64, 2026-12-25)

Shared knowledge base (not in this repository, in French): `../BaseC64/`. On-screen texts, comments and notes are in **English**.

- `make` → `build/landscape.prg`; `make vice`, `make deploy` (C64 Ultimate), `make d64`. `random.asm` comes from Demo_C64 (SUPERFORMULA).
- `intro.asm`: first page (presentation, keys; in English), VIC bank 0. The first 40 columns are drawn while it is on screen;
  its interrupt keeps the music going until the landscape appears. RUN/STOP jumps back to `start`.
- **Every handler sets the next line, then clears `$D019`** (`sta`, not `inc`): a late one waits for the next frame, and a request raised meanwhile
  chained the interrupts for ever (main loop dead, keys ignored; seen on the real C64 only, after REST reads). Keys are read in the interrupt.
- `$D021` is only written when the colour changes: every write can leave a grey dot on screen.
- `tools/gen_data.py` draws trees, houses, sprites, skies (→ `build/landscape_data.asm`); `display.asm` IRQs, scrolling, weather sprites;
  `terrain.asm` noise, mountains, hills, trees; `logic.asm` time of day, colours, weather; `music.asm` composer and player.
- Three bands (mountains 1/4, hills 1/2, ground 1 pixel per frame), each with its own `$D016` and its own charset used as a ring of 42 columns.
  **No overlap between bands**: the seams fall in lines of a single colour (mist, foot of the hills = background of the ground).
- **What is on screen never changes shape** (explicit request): new noise only comes in on the right. No visible loop either.
- `$D022/$D023` are shared by a whole band: they change when the biome boundary reaches the middle of the screen; the main colour is in colour RAM.
- `logic` runs once per frame counted by `seen`, never skipping one (skipping made events tied to `frame & 7` never happen).
- Tests: `tools/screenshots.py folder n pause [ntsc]`; `late` and `late_irq` must stay 0; `maxa` < 82 at 60 Hz (< 131 at 50 Hz).
