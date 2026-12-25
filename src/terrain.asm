// ------------------------------------------------------------------ terrain: one char column (4 pixel columns)
// A = high byte of A * Y (unsigned)
mulhi:  sta m1+1
        sta m3+1
        eor #$ff
        sta m2+1
        sta m4+1
        sec
m1:     lda sql1,y
m2:     sbc sql2,y
m3:     lda sqh1,y
m4:     sbc sqh2,y
        rts

// value of octave X (0..255) and step forward; Y, A destroyed
octave: {
        ldy oph,x
        lda ob,x
        sec
        sbc oa,x
        bcc !down+
        pha
        lda smooth,y
        tay
        pla
        jsr mulhi
        clc
        adc oa,x
        jmp !step+
!down:  eor #$ff
        adc #1
        pha
        lda smooth,y
        tay
        pla
        jsr mulhi
        sta t0
        lda oa,x
        sec
        sbc t0
!step:  pha
        // phase += speed * 32
        lda osp,x
        asl
        asl
        asl
        asl
        asl
        clc
        adc opl,x
        sta opl,x
        lda osp,x
        php
        lsr
        lsr
        lsr
        plp
        adc oph,x
        sta oph,x
        bcc !+
        lda #0                          // new random value, at a random distance
        sta oph,x
        jsr new_value
!:      pla
        rts
}
new_value: {
        lda ob,x
        sta oa,x
        jsr rand
        sta ob,x
        jsr rand
        ldy oct_range,x
        jsr mulhi
        clc
        adc oct_min,x
        sta osp,x
        rts
}

// height of plane pl, 16 columns ahead, and its slope
new_height: {
        ldx pl
        lda mul3,x
        tax
        stx oi
        jsr octave
        ldy pl
        cpy #F
        beq !far+
        ldy oi
        pha
        lda oct_amp,y
        tay
        pla
        jsr mulhi
        sta hsum
        ldx oi
        inx
        jsr octave
        ldy oct_amp,x
        jsr mulhi
        clc
        adc hsum
        sta hsum
        inx
        jsr octave
        ldy oct_amp,x
        jsr mulhi
        clc
        adc hsum
        ldx pl
        adc h_base,x
        jmp !store+
!far:   // ridges: folded noise, details stronger on the heights
        jsr fold
        sta hsum
        ldx oi
        inx
        jsr octave
        jsr fold
        ldy hsum
        jsr mulhi
        ldy #11
        jsr mulhi
        sta t1
        inx
        jsr octave
        ldy #4
        jsr mulhi
        clc
        adc t1
        sta t1
        lda hsum
        ldy #25
        jsr mulhi
        clc
        adc t1
        ldx biome+F
        ldy far_amp,x
        jsr mulhi
        clc
        adc #8
!store: sta hsum
        ldx pl
        lda xpos,x
        clc
        adc #16
        and #63
        ora plane64,x
        tay
        lda hsum
        sta hr,y
        // slope against 3 columns before: 0 = lit side (going up)
        tya
        sec
        sbc #3
        and #63
        ora plane64,x
        tax
        lda hsum
        cmp hr,x
        lda #0
        bcs !+
        lda #1
!:      sta slr,y
        rts
fold:   asl
        bcc !+
        eor #$ff
!:      rts
}

// X = plane
draw_column: {
        stx pl
        jsr next_biome
        ldx pl
        lda gslot,x
        sta slot
        tay
        lda s48l,y
        sta chp
        lda s48h,y
        clc
        adc plane_cs,x
        sta chp+1
        // default colour of the cells
        jsr set_biome
        ldx #7
!:      sta cellc,x
        dex
        bpl !-
        lda pl
        bne !+
        jsr texture_code
!:      lda #0
        sta sub
!col:   jsr new_height
        jsr pixel_column
        ldx pl
        inc xpos,x
        // pack: 2 bits per pixel
        ldy #47
!:      lda (chp),y
        asl
        asl
        ora col,y
        sta (chp),y
        dey
        bpl !-
        inc sub
        lda sub
        cmp #4
        bne !col-
        // colours -> shadow
        ldx pl
        lda shl,x
        clc
        adc slot
        sta sp
        lda shh,x
        adc #0
        sta sp+1
        ldy #0
        ldx #0
!:      lda cellc,x
        sta (sp),y
        tya
        clc
        adc #RING
        tay
        inx
        cpx #6
        bne !-
        ldx pl
        bne !+
        lda cellc+6
        ldy slot
        sta shadow+6*RING,y
        lda cellc+7
        sta shadow+7*RING,y
!:      ldy gslot,x
        iny
        cpy #RING
        bne !+
        ldy #0
!:      tya
        sta gslot,x
        inc ready,x
        rts
}

// biome of the current plane -> lit, shade; A = main colour
set_biome: {
        ldx pl
        lda biome,x
        sta bio
        clc
        adc mul5,x
        tay
        lda t_lit,y
        sta lit
        lda t_shade,y
        sta shade
        lda near
        beq !+
        cpx #F
        beq !+
        lda #2                          // near a boundary both sides fade to the common colour
        sta shade
!:      lda t_main,y
        rts
}

next_biome: {
        ldx pl
        lda pcnt,x                      // shared colours: when the boundary reaches the middle
        beq !+
        dec pcnt,x
        bne !+
        lda biome,x
        sta pbiome,x
!:      lda since,x
        cmp #20
        bcs !+
        inc since,x
!:      dec rem,x
        bne !same+
        lda #0
        sta since,x
        lda #20
        sta pcnt,x
        inc bidx,x
        lda bidx,x
        and #7
        tay
        lda blist,y
        sta biome,x
        lda blen,y
        cpx #0
        beq !+
        lsr
        cpx #1
        beq !+
        lsr
!:      sta rem,x
        cpx #0
        bne !same+
        lda bidx                        // the ground leads: draw one more biome
        clc
        adc #3
        jsr draw_biome
        ldx pl
!same:  // closeness: 0 far from a boundary, up to 224
        lda rem,x
        cmp since,x
        bcc !+
        lda since,x
!:      cmp #8
        bcs !far+
        sta t0
        lda #8
        sbc t0                          // C=0: 7 - t0
        asl
        asl
        asl
        asl
        asl
        sta near
        rts
!far:   lda #0
        sta near
        rts
}
// biome number A of the journey: never one of the two before
draw_biome: {
        and #7
        sta t1
!:      jsr rand
        and #7
        cmp #5
        bcs !-
        sta t0
        lda t1
        clc
        adc #7
        and #7
        tay
        lda blist,y
        cmp t0
        beq !-
        lda t1
        clc
        adc #6
        and #7
        tay
        lda blist,y
        cmp t0
        beq !-
        ldy t1
        lda t0
        sta blist,y
        jsr rand
        and #63
        clc
        adc #104
        sta blen,y
        rts
}

// ground: textures of rows 6 and 7. Two pairs of chars (252, 254), redrawn when the biome changes
texture_code: {
        lda since
        bne !+
        lda bidx                        // first column of a biome: draw the free pair
        and #1
        asl
        asl
        asl
        asl
        tax
        ldy bio
        lda texl,y
        sta tp
        lda texh,y
        sta tp+1
        ldy #0
!c:     lda (tp),y
        sta $4000+252*8,x
        inx
        iny
        cpy #16
        bne !c-
!:      lda bidx
        and #1
        asl
        clc
        adc #252
        ldy slot
        sta stc,y
        rts
}

// one column of 48 pixels in col
pixel_column: {
        lda #0
        .for (var i=0;i<48;i++) sta col+i
        ldx pl
        lda xpos,x
        sta xg
        and #3
        tay
        .for (var i=0;i<4;i++) {
        lda bayer+i*4,y
        sta by4+i
        }
        lda xg
        and #63
        ora plane64,x
        tay
        lda band_h,x
        sec
        sbc hr,y
        sta top
        lsr
        lsr
        lsr
        sta gcell
        lda #0
        sta dd
        cpx #F
        bne !+
        jmp mountains
!:      // ground and hills: the shade grows with the depth and on the far side of the slopes
        ldy top
        cpy #48
        bcc !loop+
        jmp !trees+
!loop:  sty cur
        ldx pl
        lda dd
        lsr
        sta t0
        lda xg
        sec
        sbc t0
        and #63
        ora plane64,x
        tax
        ldy slr,x
        ldx dd
        lda depth,x
        clc
        adc slope_add,y
        ldx pl
        cpx #M
        bne !+
        ldy cur
        cmp bottom,y                    // foot of the hills: one colour
        bcs !+
        lda bottom,y
!:      cmp near
        bcs !+
        lda near
!:      sta level
        lda cur
        and #3
        tax
        lda by4,x
        ldy lit
        cmp level
        bcs !+
        ldy shade
!:      ldx cur
        sty col,x
        inc dd
        inx
        txa
        tay
        cpy #48
        bne !loop-
!trees: jsr plant
        ldx pl
        lda mul2,x
        tax
        jsr tree
        ldx pl
        lda mul2,x
        tax
        inx
        jmp tree
}
mountains: {
        // snow line, uneven
        jsr rand
        and #3
        tax
        lda jag
        clc
        adc jag_step,x
        bmi !+
        cmp #7
        bcs !+
        sta jag
!:      ldx bio
        lda snow_line,x
        clc
        adc jag
        sta limit
        ldy top
!loop:  sty cur
        lda dd
        lsr
        sta t0
        inc dd
        lda xg
        sec
        sbc t0
        and #63
        ora #128
        tax
        lda slr,x                       // 0 lit, 1 shade
        sta t1
        lda #48
        sec
        sbc cur                         // height of the pixel
        sta t0
        cmp #15
        bcs !+
        tax
        lda cur
        and #3
        tay
        lda by4,y
        cmp mist,x
        bcs !+
        ldx #0                          // mist
        beq !put+
!:      ldx t1
        lda dd
        and #7
        adc limit
        adc snow_side,x
        cmp t0
        lda t1
        eor #1                          // lit 1, shade 0
        bcs !rock+
        adc #2                          // snow: 3 / 2
        bne !tax+
!rock:  adc #0                          // C=1: 2 / 1
!tax:   tax
!put:   ldy cur
        stx col,y
        iny
        cpy #48
        bne !loop-
        rts
}

// ---- trees
plant: {
        ldx pl
        lda twait,x
        beq !+
        dec twait,x
        rts
!:      lda mul2,x
        tax
        lda scnt,x
        beq !free+
        inx
        lda scnt,x
        beq !free+
        rts
!free:  stx oi
        jsr rand
        ldx pl
        bne !tree+
        cmp #34
        bcs !tree+
        lda bio
        cmp #4
        beq !tree+
        lda sub                         // house: aligned on the cells
        beq !+
        rts
!:      ldy #30
        lda bio
        bne !pic+
        iny
        bne !pic+
!tree:  jsr rand
        ldy #3
        jsr mulhi
        sta t0
        ldx pl
        lda bio
        clc
        adc mul5,x
        sta t1
        asl
        adc t1
        adc t0
        tay
!pic:   ldx oi
        lda imgl,y
        sta spl,x
        lda imgh,y
        sta sph,x
        lda imgw,y
        sta scnt,x
        lda imgt,y
        sta shgt,x
        lda imgc,y
        cmp #17
        bne !+
        jsr rand                        // autumn: yellow or red
        asl
        lda #7
        bcc !+
        lda #2
!:      sta scol,x
        // foot: height of the ground under the middle of the picture
        lda scnt,x
        lsr
        clc
        adc xg
        and #63
        ldx pl
        ora plane64,x
        tax
        ldy pl
        lda band_h,y
        sec
        sbc hr,x
        clc
        adc #2
        ldx oi
        cpy #0
        bne !+
        ldy scnt,x
        cpy #16
        bne !+
        and #$f8                        // house
        clc
        adc #8
!:      sec
        sbc shgt,x
        bcs !+
        lda #0
!:      sta stop,x
        // distance to the next one
        ldy pl
        lda bio
        clc
        adc mul5,y
        tay
        jsr rand
        and gap_mask,y
        clc
        adc gap_min,y
        ldy pl
        sta twait,y
        lda scnt,x
        cmp #16
        bne !+
        lda #22
        sta twait,y
!:      rts
}
// column of tree X, if there is one
tree: {
        lda scnt,x
        bne !+
        rts
!:      dec scnt,x
        lda spl,x
        sta tp
        clc
        adc shgt,x
        sta spl,x
        lda sph,x
        sta tp+1
        adc #0
        sta sph,x
        lda shgt,x
        sta theight
        lda scol,x
        sta tcol
        lda stop,x
        tax
        ldy #0
!loop:  cpx #48
        bcs !end+
        lda (tp),y
        beq !next+
        cmp #3
        beq !main+
        bcs !special+
!put:   sta col,x
!next:  inx
        iny
        cpy theight
        bne !loop-
!end:   rts
!main:  sta col,x
        lda tcol
        cmp #16
        beq !next-
        sta t0
        txa
        lsr
        lsr
        lsr
        cmp gcell
        bcs !next-                      // the cell of the ground line keeps its colour
        sty t1
        tay
        lda t0
        sta cellc,y
        ldy t1
        jmp !next-
!special: cmp #4
        bne !+
        lda #0
        beq !put-
!:      sty t1
        cmp #5
        bne !roof+
        lda #8                          // window: black by day, yellow at night
        bne !cell+
!roof:  lda bio
        beq !+
        lda #2
        bne !cell+
!:      lda #1
!cell:  sta t0
        txa
        lsr
        lsr
        lsr
        tay
        lda t0
        sta cellc,y
        ldy t1
        lda #3
        bne !put-
}

// ------------------------------------------------------------------ data
.align $100
sql1:   .fill 512, <floor(i*i/4)
sqh1:   .fill 512, >floor(i*i/4)
sql2:   .fill 512, <floor((i-255)*(i-255)/4)
sqh2:   .fill 512, >floor((i-255)*(i-255)/4)
smooth: .fill 256, round(255*(i/256)*(i/256)*(3-2*i/256))
mul2:   .byte 0,2,4
mul3:   .byte 0,3,6
mul5:   .byte 0,5,10
plane64: .byte 0,64,128
plane_cs: .byte $40,$48,$50
s48l:   .fill RING, <(i*48)
s48h:   .fill RING, >(i*48)
shl:    .byte <shadow,<(shadow+8*RING),<(shadow+16*RING)
shh:    .byte >shadow,>(shadow+8*RING),>(shadow+16*RING)
band_h: .byte 64,48,48
// octaves: speed (2048 / columns between two random values), amplitude
oct_min:   .byte 32,90,160, 38,98,160, 54,146,160
oct_range: .byte 50,130,95, 58,130,95, 84,109,95
oct_amp:   .byte 10,4,2, 14,5,2, 0,0,0
h_base:    .byte 17,13,0
far_amp:   .byte 255,235,190,210,150             // snow, forest, meadow, autumn, desert
snow_line: .byte 14,24,27,25,90
snow_side: .byte 0,6
jag_step:  .byte 255,0,0,1
mist:   .byte 255,255,240,220,200,180,160,136,112,92,72,56,40,24,12
bayer:  .for (var y=0;y<4;y++) .for (var x=0;x<4;x++) .byte 8+16*List().add(0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5).get(y*4+x)
depth:  .fill 48, min(200, i*5)
slope_add: .byte 0,56
bottom: .fill 48, i<34 ? 0 : min(255,(i-33)*22)
// snow, forest, meadow, autumn, desert: ground, hills, mountains
t_lit:   .byte 3,3,3,2,3,  3,3,3,3,3,  0,0,0,0,0
t_shade: .byte 2,0,2,0,2,  2,2,2,2,2,  0,0,0,0,0
t_main:  .byte 1,5,5,7,7,  1,5,5,2,7,  1,1,1,1,1
gap_min: .byte 9,7,16,12,34,  4,3,9,7,20
gap_mask: .byte 15,15,31,15,63,  7,3,15,15,31
texl:   .byte <tex0,<tex1,<tex2,<tex3,<tex4
texh:   .byte >tex0,>tex1,>tex2,>tex3,>tex4
