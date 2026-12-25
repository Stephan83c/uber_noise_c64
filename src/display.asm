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
        // sprites of the top: 0-1 clouds, 2 sun or moon, 3-4 snow; 5-7 wait for the hills
        lda #52
        sta $d001
        lda #59
        sta $d003
        lda #55
        sta $d005
        lda #51
        sta $d007
        sta $d009
        lda #141
        sta $d00b
        sta $d00d
        sta $d00f
        lda cxl
        sta $d000
        lda cxl+1
        sta $d002
        lda sunh
        sta $d004
        lda #$f8
        sta $d017
        lda #$fb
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
        inc frame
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
!done:  jsr weather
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

// ---- line 70: sky colours, then the seam between mountains and hills
irq_b:  pha
        txa
        pha
        tya
        pha
        lda #$ff
        sta $d019
        ldx #72
        lda $d012
        cmp #72
        bcc !+
        inc late_irq
        tax
        inx
        inx
!:
!l:     lda skycur,x
        cmp skycur-1,x                  // same colour: no write (each one can leave a grey dot)
        beq !same+
!w:     cpx $d012
        bne !w-
        sta $d021
!same:  inx
        cpx #85
        bcc !l-
        lda #85
!w:     cmp $d012
        bne !w-
        // lines 85-90: a single colour. Clouds and sun are over: the snow takes their sprites
        lda wxl
        sta $d000
        lda wxl+1
        sta $d002
        lda wxl+2
        sta $d004
        lda wmsb
        sta $d010
        lda wmask
        sta $d015
        lda #93
        sta $d001
        sta $d003
        sta $d005
        sta $d007
        sta $d009
        lda #$ff
        sta $d017
        sta $d01d
        lda wptr
        sta SCR+$3f8
        lda wptr+1
        sta SCR+$3f9
        lda wptr+2
        sta SCR+$3fa
        lda wcolor
        sta $d027
        sta $d028
        sta $d029
        lda #$10
        ora fine+F
        sta $d016
        ldx #91
!l:     lda skycur,x
        cmp skycur-1,x                  // same colour: no write (each one can leave a grey dot)
        beq !same+
!w:     cpx $d012
        bne !w-
        sta $d021
!same:  inx
        cpx #113
        bcc !l-
        lda #112
!w:     cmp $d012
        bne !w-
        lda #141                        // the row above has started: next row
        sta $d001
        sta $d003
        sta $d005
        sta $d007
        sta $d009
!l:     lda skycur,x
        cmp skycur-1,x                  // same colour: no write (each one can leave a grey dot)
        beq !same+
!w:     cpx $d012
        bne !w-
        sta $d021
!same:  inx
        cpx #139
        bcc !l-
        lda #138
!w:     cmp $d012
        bne !w-
        // line 138: only haze on both sides of the seam; $D018 must change in the border
        lda #$10
        ora fine+M
        tax
        lda #$62
        ldy regs+2
        .fill 15, NOP
        nop
        sta $d018
        stx $d016
        sty $d022
        lda regs+3
        sta $d023
        lda #183
        sta $d012
        lda #<irq_c
        sta $fffe
        lda #>irq_c
        sta $ffff
        lda #$ff                        // forget a request raised while waiting: otherwise a late interrupt
        sta $d019                       // makes them follow one another for ever and the main loop starves
        jsr shift_mid16
        jmp irq_end

// ---- line 183: seam between hills and ground, then music
irq_c:  pha
        txa
        pha
        tya
        pha
        lda #$ff
        sta $d019
        lda #188
        .for (var i=0;i<8;i++) sta $d001+2*i
        lda #$10
        ora fine+G
        tax
        ldy regs+3                      // the base of the hills is the background of the ground
        lda #186
!:      cmp $d012
        bne !-
        lda regs
        sta i0
        lda #$60
        .fill 20, NOP
        sta $d018
        sty $d021
        stx $d016
        ldy i0
        sty $d022
        lda regs+1
        sta $d023
        lda #191
!:      cmp $d012
        bne !-
        lda #230
        .for (var i=0;i<8;i++) sta $d001+2*i
        lda #251                        // set now: if the music ends late the interrupt is not lost
        sta $d012
        lda #<irq_a
        sta $fffe
        lda #>irq_a
        sta $ffff
        lda #$ff                        // forget a request raised while waiting: otherwise a late interrupt
        sta $d019                       // makes them follow one another for ever and the main loop starves
        jsr shift_ground67
        jsr mus_irq
        jsr scan_keys
        lda $d012
        cmp maxc
        bcc !+
        sta maxc
!:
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
!x:     lda frame
        lsr
        bcs !next+
        lda wxl,x                       // wind
        bne !dec+
        lda wxh,x
        bne !dech+
        lda #1                          // 0 -> 376: out of sight on the right
        sta wxh,x
        lda #121
        sta wxl,x
        bne !dec+
!dech:  dec wxh,x
!dec:   dec wxl,x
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
        sta wmsb
        .for (var i=3;i<8;i++) {
        lda wxl+i
        sta $d000+2*i
        lda wptr+i
        sta SCR+$3f8+i
        }
        lda wcolor
        .for (var i=3;i<8;i++) sta $d027+i
        // clouds: 1 pixel every 4 or 8 frames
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
!c1:    // $D010 and $D015 of the top
        lda wmsb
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
!:      sta $d010
        lda wmask
        and #$f8
        ora #7
        sta $d015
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
