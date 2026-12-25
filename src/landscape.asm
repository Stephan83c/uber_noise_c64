//============================================================================
// LANDSCAPE: endless random landscape for the C64 (50 and 60 Hz, 1 MHz).
// Three bands with their own hardware scroll and their own charset (one char per cell, drawn column by
// column just before it comes in on the right). The seams are hidden in lines of a single colour.
// What is on screen never changes shape. Made with the help of Claude.
//============================================================================
// $0801 code   $2E00-$3FFF first page   $4000 ground charset  $4800 hills  $5000 mountains  $5800 screen  $5C00 sprites   $6A00 sky and seams
// $8000 trees, skies   $A800 scrolling, interrupts   $E000 variables   $01 = $35
// Raster: 251 scroll + sprites, 70-138 sky and first seam, 180 second seam + music
.encoding "screencode_upper"
.const SEED=$cff0
.const SCR=$5800
.const COL=$d800
.const RING=42                  // columns in each charset
.const G=0                      // planes: ground, hills (mid), mountains (far)
.const M=1
.const F=2
.const WHITE=1
.const NSTARS=22

.pc = $02 "ZP" virtual
rnd:    .word 0
t0:     .byte 0
t1:     .byte 0
mn:     .byte 0
mh:     .byte 0
tp:     .word 0                 // tree picture
chp:    .word 0                 // charset column
sp:     .word 0
pl:     .byte 0                 // plane being drawn
slot:   .byte 0
sub:    .byte 0                 // pixel column 0..3
col:    .fill 48,0              // pixel column being built
by4:    .fill 4,0               // dither thresholds of this column
top:    .byte 0
lit:    .byte 0
shade:  .byte 0
level:  .byte 0
near:   .byte 0                 // closeness of a biome boundary
dd:     .byte 0
bio:    .byte 0
cur:    .byte 0
oi:     .byte 0
hsum:   .byte 0
gcell:  .byte 0
tcol:   .byte 0
theight: .byte 0
cellc:  .fill 8,0               // colour of each cell of the column
xg:     .byte 0
seen:   .byte 0
limit:  .byte 0
lp:     .word 0
// IRQ only
frame:  .byte 0
i0:     .byte 0
i1:     .byte 0
i2:     .byte 0
mp:     .word 0
.errorif * > $f0, "zero page full"

.pc = $e000 "Variables" virtual
VARS:
skycur: .fill 256,0
hr:     .fill 192,0             // heights, 64 per plane
.fill 64,0
slr:    .fill 192,0             // slopes: 0 lit, 1 shade
.fill 64,0
shadow: .fill 3*8*RING,0        // logical colour of every cell, by plane, row, column
stc:    .fill RING,0            // ground: code of the two texture rows
oa:     .fill 9,0               // octaves: from, to, phase, speed
ob:     .fill 9,0
opl:    .fill 9,0
oph:    .fill 9,0
osp:    .fill 9,0
xpos:   .fill 3,0
gslot:  .fill 3,0               // next column to draw
lslot:  .fill 3,0               // column shown at the left
ready:  .fill 3,0
fine:   .fill 3,0
bidx:   .fill 3,0               // biome of each plane
biome:  .fill 3,0
rem:    .fill 3,0
since:  .fill 3,0
pbiome: .fill 3,0               // biome used for the shared colours
pcnt:   .fill 3,0
blist:  .fill 8,0
blen:   .fill 8,0
scnt:   .fill 4,0               // trees being drawn, 2 per plane
spl:    .fill 4,0
sph:    .fill 4,0
stop:   .fill 4,0
shgt:   .fill 4,0
scol:   .fill 4,0
twait:  .fill 2,0
jag:    .byte 0
regs:   .fill 6,0               // current $D022/$D023: ground, hills, mountains
regi:   .byte 0
phase:  .byte 0                 // 0 day 1 dusk 2 night 3 dawn
ptime:  .word 0
crmap:  .fill 32,0              // logical colour -> colour RAM
rp:     .byte 0                 // colour RAM repaint, 0..41
skyi:   .byte 0
skysrc: .byte 0
wtype:  .byte 0                 // 0 snow 1 rain
wwant:  .byte 0                 // 0 none 1 snow 2 rain
wcount: .byte 0
wmask:  .byte 0
wcolor: .byte 0
wxl:    .fill 8,0
wxh:    .fill 8,0
wph:    .fill 8,0
wptr:   .fill 8,0
whide:  .fill 8,0               // $FF: sprite hidden
wmsb:   .byte 0
wleft:  .byte 0                 // low byte of X = -1: 503 at 50 Hz, 511 at 60 Hz
wend:   .byte 0                 // X = -17
wowed:  .byte 0                 // steps of wind still to do
wnow:   .byte 0
topw:   .byte 0                 // 1: rain or snow also takes the sprites of the clouds and of the sun
topn:   .byte 0                 // the same, for this frame
cxl:    .fill 2,0
cxh:    .fill 2,0
sunl:   .byte 0
sunm:   .byte 0
sunh:   .byte 0
sunp:   .byte 0
sunc:   .byte 0
cloudc: .byte 0
birdx:  .byte 0                 // the traveller: a bird on the left, sprite 5
birdxl: .byte 0
birdw:  .byte 0                 // place in the journey
birdy:  .byte 0
birdp:  .byte 0
birdt:  .byte 0                 // frames left in this position of the wings
birdi:  .byte 0                 // place in the list of positions
birds:  .byte 0                 // place in the slow drift
stari:  .byte 0
row67:  .byte 0
row16:  .byte 0
shifted: .byte 0
is_pal: .byte 0
late:   .byte 0                 // tests: columns not ready in time
late_irq: .byte 0               // tests: sky loop entered too late
maxa:   .byte 0                 // tests: last line of the bottom IRQ (from 251)
maxc:   .byte 0                 // tests: last line of the music IRQ
key:    .byte 0
space_hit: .byte 0
stop_hit: .byte 0
alive:  .byte 0                 // tests: turns of the main loop
blank:  .byte 0                 // page off: its interrupt only plays the music
icol:   .byte 0                 // columns of the first screen already drawn
#import "music_vars.asm"
VARSEND:
.errorif * > $fff0, "variables too long"
.label seed0=$02a7

.pc = $0801 "BASIC"
:BasicUpstart(start)
.pc = $0820 "Code"
start:  sei
        cld
        ldx #$ff
        txs
        jsr seed_init
        lda #$7f
        sta $dc0d
        sta $dd0d
        lda $dc0d
        lda $dd0d
        lda #$35
        sta $01
        lda #0
        sta $d011
        sta $d015
        sta $d01c
        sta $d020
        sta $d021
        sta $d01a
        tax
!:      .for (var p=VARS;p<VARSEND;p+=256) sta p,x
        inx
        bne !-
        ldx #$ed
!:      sta $02,x
        dex
        cpx #$ff
        bne !-
        lda seed0
        sta rnd
        lda seed0+1
        sta rnd+1
        lda $02a6
        sta is_pal
        lda #$90                        // keys held at start do not count
        sta key
        jsr mus_init
        jsr intro                       // comes back with the interrupt of the page still playing the music
        lda $dd00
        and #$fc
        ora #2
        sta $dd00
        jsr init_colors
        ldx #0                          // first screen
!:      stx t1
        txa
        pha
        jsr shift_ground
        jsr shift_ground67
        jsr shift_mid
        jsr shift_mid16
        jsr shift_far
        pla
        tax
        inx
        cpx #40
        bne !-
        lda #42
        sta rp
        sei
        lda #0
        sta frame
        sta seen
        lda #$20                        // the bird, sprite 5, is the only one in multicolour: white, dark grey, orange
        sta $d01c
        lda #1
        sta $d027+5
        lda #11
        sta $d025
        lda #8
        sta $d026
        lda #<irq_a
        sta $fffe
        lda #>irq_a
        sta $ffff
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #251
        sta $d012
        lda #$1b
        sta $d011
        lda #1
        sta $d01a
        sta $d019
        cli
main:   ldx #G
        jsr need
        ldx #M
        jsr need
        ldx #F
        jsr need
        jsr mus_compose
        inc alive
        lda frame
        cmp seen
        beq main
        inc seen                        // one by one: no frame is skipped, even after a long drawing
        jsr logic
        jmp main
need:   lda ready,x
        cmp #2
        bcs !+
        jmp draw_column
!:      rts
nmi:    rti

#import "terrain.asm"
#import "logic.asm"
#import "music.asm"
#import "random.asm"
.errorif * > $2e00, "code too long"
.pc = $3800 "First page"
#import "intro.asm"
#import "landscape_data.asm"
.errorif * > $6a00, "sprites too long"
.pc = $6a00 "Raster"
#import "raster.asm"
.errorif * > $7fc0, "raster too long"
.pc = $7fc0 "Blank sprite"
        .fill 64,0
.pc = $a800 "Display"
.errorif trees_end > $a800, "trees too long"
#import "display.asm"
.errorif * > $cf00, "display too long"
