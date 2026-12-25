// ------------------------------------------------------------------ interrupts, scrolling, sprites
.macro ShiftRow(adr) {
        .for (var c=0;c<39;c++) {
        lda adr+c+1
        sta adr+c
        }
}
// next column: Y = its place in the ring (screen column 39)
.macro Advance(p) {
        ldx lslot+p
        inx
        cpx #RING
        bne !+
        ldx #0
!:      stx lslot+p
        txa
        clc
        adc #39
        cmp #RING
        bcc !+
        sbc #RING
!:      tay
        dec ready+p
}
.macro NewCells(p,row0,rows) {
        ldx mul6,y
        .for (var r=0;r<rows;r++) {
        stx SCR+(row0+r)*40+39
        .if (r<rows-1) inx
        }
        .for (var r=0;r<rows;r++) {
        ldx shadow+p*8*RING+r*RING,y
        lda crmap,x
        sta COL+(row0+r)*40+39
        }
}
shift_ground: {
        .for (var r=17;r<22;r++) {
        :ShiftRow(SCR+r*40)
        :ShiftRow(COL+r*40)
        }
        :Advance(G)
        :NewCells(G,17,5)
        lda #1
        sta row67                       // the three bottom rows are moved later (seam IRQ)
        rts
}
shift_ground67: {
        lda row67
        bne !+
        rts
!:      lda #0
        sta row67
        .for (var r=22;r<25;r++) {
        :ShiftRow(SCR+r*40)
        :ShiftRow(COL+r*40)
        }
        lda lslot+G
        clc
        adc #39
        cmp #RING
        bcc !+
        sbc #RING
!:      tay
        lda mul6,y
        clc
        adc #5
        sta SCR+22*40+39
        ldx stc,y
        stx SCR+23*40+39
        inx
        stx SCR+24*40+39
        .for (var r=5;r<8;r++) {
        ldx shadow+r*RING,y
        lda crmap,x
        sta COL+(17+r)*40+39
        }
        rts
}
shift_mid: {
        .for (var r=11;r<16;r++) {
        :ShiftRow(SCR+r*40)
        :ShiftRow(COL+r*40)
        }
        :Advance(M)
        :NewCells(M,11,5)
        lda #1
        sta row16
        rts
}
shift_mid16: {                          // last row of the hills: after the first seam
        lda row16
        bne !+
        rts
!:      lda #0
        sta row16
        :ShiftRow(SCR+16*40)
        :ShiftRow(COL+16*40)
        lda lslot+M
        clc
        adc #39
        cmp #RING
        bcc !+
        sbc #RING
!:      tay
        lda mul6,y
        clc
        adc #5
        sta SCR+16*40+39
        ldx shadow+M*8*RING+5*RING,y
        lda crmap,x
        sta COL+16*40+39
        rts
}
shift_far: {
        .for (var r=5;r<11;r++) :ShiftRow(SCR+r*40)     // colour RAM is the same everywhere
        :Advance(F)
        :NewCells(F,5,6)
        rts
}

// ---- line 251
irq_a:  pha
        txa
        pha
        tya
        pha
        lda #70                         // next line set at once: it is not lost if this one ends late
        sta $d012
        lda #<irq_b
        sta $fffe
        lda #>irq_b
        sta $ffff
        lda #$ff
        sta $d019
        lda #$64
        sta $d018
        lda #$10
        sta $d016                       // the sky does not scroll
        lda skycur+72
        sta $d021
        lda regs+4
        sta $d022
        lda regs+5
        sta $d023
        // sprites of the top: 0-1 clouds, 2 sun or moon (or weather when it rains or snows hard), 5 bird, others weather
        lda #51
        sta $d007
        sta $d009
        sta $d00d
        sta $d00f
        lda birdy
        sta $d00b
        lda birdx
        sta $d00a
        lda topw
        sta topn                        // the same choice for the whole frame
        beq !clear+
        lda #51
        sta $d001
        sta $d003
        sta $d005
        lda #$df
        sta $d017
        sta $d01d
        lda wcolor
        sta $d027
        sta $d028
        sta $d029
        jmp !top+
!clear: lda #52
        sta $d001
        lda #59
        sta $d003
        lda #55
        sta $d005
        lda cxl
        sta $d000
        lda cxl+1
        sta $d002
        lda sunh
        sta $d004
        lda #$d8
        sta $d017
        lda #$db
        sta $d01d
        lda #112
        sta SCR+$3f8
        lda #113
        sta SCR+$3f9
        lda sunp
        sta SCR+$3fa
        lda cloudc
        sta $d027
        sta $d028
        lda sunc
        sta $d029
!top:
        inc frame
        lda #$ff                        // all of them, always: see raster.asm
        sta $d015
        jsr weather                     // first: nothing of the sky moves while it is on screen
        lda #0
        sta shifted
        // ground: 1 pixel per frame
        dec fine+G
        bpl !+
        lda ready+G
        beq !late+
        lda #7
        sta fine+G
        inc shifted
        jsr shift_ground
        jmp !+
!late:  inc fine+G
        inc late
!:      // hills: every 2 frames
        lda frame
        lsr
        bcc !far+
        dec fine+M
        bpl !done+
        lda ready+M
        beq !late+
        lda #7
        sta fine+M
        inc shifted
        jsr shift_mid
        jmp !done+
!late:  inc fine+M
        inc late
        jmp !done+
!far:   // mountains: every 4 frames
        lsr
        bcc !done+
        dec fine+F
        bpl !done+
        lda ready+F
        beq !late+
        lda #7
        sta fine+F
        inc shifted
        jsr shift_far
        jmp !done+
!late:  inc fine+F
        inc late
!done:
        lda shifted
        bne !+
        jsr repaint
!:      // test: how many lines did all this take?
        lda $d012
        ldx $d011
        bmi !high+
        cmp #251
        bcs !low+
        clc                             // already in the next frame
        ldx is_pal
        beq !ntsc+
        adc #61
        jmp !m+
!ntsc:  adc #12
        jmp !m+
!high:  clc
        adc #5
        jmp !m+
!low:   sbc #251
!m:     cmp maxa
        bcc !+
        sta maxa
!:      jmp irq_end

irq_end: pla
        tay
        pla
        tax
        pla
        rti

// SPACE and RUN/STOP, read on every frame: a short press is never missed. key = keys down at the last reading
scan_keys: {
        lda #$7f
        sta $dc00
        lda $dc01
        eor #$ff
        and #$90
        tax
        eor key
        stx key
        and key                         // only what has just been pressed
        sta i0
        and #$10
        beq !+
        sta space_hit
!:      lda i0
        bpl !+
        sta stop_hit
!:      rts
}

// ---- one column of colour RAM per frame after a change of light
repaint: {
        ldy rp
        cpy #RING
        bcc !+
        rts
!:      inc rp
        .for (var p=0;p<2;p++) {
        tya
        sec
        sbc lslot+p
        bcs !+
        adc #RING
!:      cmp #40
        bcs !skip+
        sta i0
        .for (var r=0;r<(p==0?8:6);r++) {
        ldx shadow+p*8*RING+r*RING,y
        lda crmap,x
        ldx i0
        sta COL+((p==0?17:11)+r)*40,x
        }
!skip:
        }
        cpy #40
        bcs !+
        lda crmap+WHITE
        .for (var r=5;r<11;r++) sta COL+r*40,y
!:      rts
}

// ---- snow, rain, clouds, sun
weather: {
        lda frame                       // wind: every 2 frames, but one later when the ground is about to be shifted (busy frame)
        lsr
        bcs !+
        inc wowed
!:      ldy #0
        lda fine+G
        beq !+
        lda wowed
        beq !+
        dec wowed
        iny
!:      sty wnow
        ldx #7
!l:     lda wtype
        bne !rain+
        lda frame
        and #1
        bne !x+
        lda wslow,x                     // two speeds: depth
        beq !fall+
        lda frame
        and #2
        bne !x+
!fall:  inc wph,x
        lda wph,x
        cmp #21
        bcc !+
        lda #0
        sta wph,x
!:      clc
        adc #116
        sta wptr,x
        bne !x+
!rain:  lda wph,x
        clc
        adc #4
        cmp #21
        bcc !+
        sbc #21
!:      sta wph,x
        clc
        adc #137
        sta wptr,x
!x:     lda wnow
        beq !next+
        lda wxl,x                       // wind. From 335 down to -16: out of sight on both sides
        bne !dec+
        lda wxh,x
        bne !dech+
        inc wxh,x                       // -1
        lda wleft
        sta wxl,x
        bne !next+
!dech:  dec wxh,x
!dec:   dec wxl,x
        lda wxl,x
        cmp wend
        bne !next+
        lda wxh,x
        beq !next+
        lda #<335
        sta wxl,x
!next:  dex
        bpl !l-
        lda #0
        ldx #7
!:      lda wxh,x
        lsr
        rol i0
        dex
        bpl !-
        lda i0
        and #$df                        // sprite 5 is the bird
        sta wmsb
        .for (var i=3;i<8;i++) .if (i!=5) {
        lda wxl+i
        sta $d000+2*i
        lda wptr+i
        ora whide+i
        sta SCR+$3f8+i
        }
        lda wcolor
        .for (var i=3;i<8;i++) .if (i!=5) sta $d027+i
        lda birdp
        sta SCR+$3f8+5
        lda topn
        beq !+
        .for (var i=0;i<3;i++) {
        lda wxl+i
        sta $d000+2*i
        lda wptr+i
        ora whide+i
        sta SCR+$3f8+i
        }
!:      // clouds: 1 pixel every 4 or 8 frames
        lda frame
        and #3
        bne !c1+
        ldx #0
        jsr cloud
        lda frame
        and #7
        bne !c1+
        ldx #1
        jsr cloud
!c1:    // $D010 of the top
        lda wmsb
        ldx topn
        bne !m+
        and #$f8
        ldx cxh
        beq !+
        ora #1
!:      ldx cxh+1
        beq !+
        ora #2
!:      ldx sunm
        beq !+
        ora #4
!:
!m:     sta $d010
        rts
cloud:  lda cxl,x
        bne !dec+
        lda cxh,x
        bne !dech+
        lda #1
        sta cxh,x
        lda #121
        sta cxl,x
        bne !dec+
!dech:  dec cxh,x
!dec:   dec cxl,x
        rts
}
mul6:   .fill RING, i*6
wslow:  .byte 0,1,0,1,0,1,1,0
