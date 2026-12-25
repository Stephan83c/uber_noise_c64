# Endless landscape: Uber Noise on the Commodore 64

A demo by Stephan, made with the help of Claude. Mountains, forests and deserts scroll by forever at 50/60 frames per second on a stock
1 MHz C64, with snow, rain, day and night. The landscape and the music are drawn at random at every start.

![Autumn dusk with a house](docs/autumn.png)

| Snow | Forest | Desert | Night |
|---|---|---|---|
| ![Snow](docs/snow.png) | ![Forest](docs/forest.png) | ![Desert](docs/desert.png) | ![Night](docs/night.png) |

## How to use

The first page says what the demo is and which keys to use.

- **SPACE** starts, then skips to the next time of day: day, dusk, night, dawn.
- **RUN/STOP** goes back to the first page and draws a new world, with new music.

PAL (50 Hz) and NTSC (60 Hz) are detected at start. The 50 Hz version was tested on a C64 Ultimate and in VICE, the 60 Hz version in VICE only.

## What is inside

- **Terrain**: a simplified *Uber Noise*, after the technique Hello Games presented for *No Man's Sky*: layers of noise folded into ridges,
  with more detail on the heights. Slope erosion and domain warping are left out.
- **Five landscapes** in random order: snow, forest, meadow, autumn, desert. What is on screen never changes shape: new terrain only comes
  in on the right.
- **Three scrolling planes**, each with its own hardware scroll and its own character set, drawn column by column just before they show.
  Mist hides the seams.
- **Weather and sky**: snow and rain in multiplexed sprites, raster gradients, sun, moon, stars, houses whose windows light up in the evening.
- **A traveller**: a bird flaps its wings, flies ahead and drops back while the world goes by.
- **Music** composed by the program: bass, harp and flute with an echo.

## Build

You need [Kick Assembler](http://theweb.dk/KickAssembler/) (Java) and Python 3.

```
make KICKASS=/path/KickAss.jar      # build/landscape.prg
make vice                           # run it in VICE
make deploy ULTIMATE=address        # run it on a C64 Ultimate
make d64                            # disk image (needs c1541)
```

On the C64: `LOAD"LANDSCAPE",8` then `RUN`.

## Licence

[GPL v3](LICENSE).
