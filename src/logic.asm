// ------------------------------------------------------------------ once per frame: time of day, colours, weather
init: {
        ldx #0
!:      lda #252
        sta SCR,x
        sta SCR+$100,x
        sta SCR+$200,x
        sta SCR+$2e8,x
        lda sky0,x
        sta skycur,x
        lda #0
        sta $5000+$700,x                // blank char of the sky
        inx
        bne !-
        ldx #23                         // stars: chars 253-255
!:      lda star_chars,x
        sta $5000+253*8,x
        dex
        bpl !-
        ldx #31
!:      lda cr_day,x
        sta crmap,x
        dex
        bpl !-
        ldx #8
!:      jsr new_value
        jsr new_value
        jsr rand
        sta oph,x
        dex
        bpl !-
        // journey
        lda #255
        ldx #7
!:      sta blist,x
        dex
        bpl !-
        lda #0
        jsr draw_biome
        lda #1
        jsr draw_biome
        lda #2
        jsr draw_biome
        lda #3
        jsr draw_biome
        ldx #2
!:      lda blist
        sta biome,x
        sta pbiome,x
        lda #7
        sta fine,x
        lda #20
        sta since,x
        lda #2                          // first new column goes to column 39
        sta lslot,x
        lda #0
        sta gslot,x
        dex
        bpl !-
        lda blen
        clc
        adc #41
        sta rem
        lda blen
        lsr
        clc
        adc #41
        sta rem+1
        lda blen
        lsr
        lsr
        clc
        adc #41
        sta rem+2
        ldx #15                         // first texture
        lda blist
        tay
        lda texl,y
        sta tp
        lda texh,y
        sta tp+1
        ldy #15
!:      lda (tp),y
        sta $4000+252*8,y
        dey
        bpl !-
        // heights ahead of the first column
        ldx #2
!p:     stx pl
        lda #240
        sta xpos,x
!:      jsr new_height
        ldx pl
        inc xpos,x
        bne !-
        dex
        bpl !p-
        ldx #5
!:      stx regi
        jsr step_color
        ldx regi
        dex
        bpl !-
        // weather sprites: spread out
        ldy #247
        lda is_pal
        bne !+
        ldy #255
!:      sty wleft
        tya
        sec
        sbc #16
        sta wend
        ldx #7
!:      lda wx0,x
        sta wxl,x
        lda wx1,x
        sta wxh,x
        jsr rand
        and #15
        sta wph,x
        lda #$ff
        sta whide,x
        dex
        bpl !-
        inc birdt
        lda #50
        sta birdx
        jsr bird
        jsr rand
        sta cxl
        jsr rand
        lsr
        sta cxl+1
        inc cxh
        lda #<340
        sta sunh
        inc sunm
        lda #114
        sta sunp
        lda #7
        sta sunc
        lda #1
        sta cloudc
        lda #<1800
        sta ptime
        lda #>1800
        sta ptime+1
        jmp set_weather
}

init_colors: {
        ldx #0
        lda #9
!:      sta COL,x
        sta COL+$100,x
        sta COL+$200,x
        sta COL+$2e8,x
        inx
        bne !-
        rts
}

// ---- the bird: flaps, glides, drifts slowly. It must stay between lines 139 and 181, away from the two seams
bird: {
        dec birdt
        bne !drift+
        ldx birdi
        inx
        lda bird_pos,x
        bpl !+
        ldx #0
        jsr rand                        // from time to time, a second series of flaps without gliding
        and #3
        bne !g+
        ldx #6
!g:     lda bird_pos,x
!:      stx birdi
        clc
        adc #(spr_bird0-$4000)/64
        sta birdp
        lda bird_len,x
        sta birdt
!drift: lda seen
        and #3
        bne !+
        inc birds
!:      lda birds
        and #63
        tax
        lda bird_sin,x
        clc
        adc #139
        ldx birdi                       // the body rises when the wings go down
        clc
        adc bird_dy,x
        sta birdy
        // forward to three quarters of the screen (X 50 to 249), then back: 41 seconds, speed in 1/256 pixel
        lda seen
        and #7
        bne !+
        inc birdw
!:      ldx birdw
        bmi !back+
        lda birdxl
        clc
        adc bird_v,x
        sta birdxl
        bcc !+
        inc birdx
!:      rts
!back:  lda birdxl
        sec
        sbc bird_v-128,x
        sta birdxl
        bcs !+
        dec birdx
!:
        rts
}
bird_pos: .byte 0,1,2,3,4,5, 0,1,2,3,4,5, 0,1,2,3,4,5, 1, 255
bird_len: .byte 5,3,3,3,5,4, 5,3,3,3,5,4, 5,3,3,3,5,4, 26
bird_dy:  .byte 2,2,1,0,0,1, 2,2,1,0,0,1, 2,2,1,0,0,1, 1
bird_sin: .fill 64, round(3+3*sin(toRadians(i*360/64)))
bird_v:   .fill 128, round(78*sin(toRadians((i+0.5)*180/128)))

logic: {
        jsr sun
        jsr bird
        // time of day
        lda ptime
        bne !+
        dec ptime+1
!:      dec ptime
        lda ptime
        ora ptime+1
        bne !+
        jsr next_phase
!:      lda stop_hit
        beq !+
        jmp start                       // RUN/STOP: back to the first page, and a new world
!:      lda space_hit                   // SPACE: skip to the next time of day
        beq !+
        lda #0
        sta space_hit
        jsr next_phase
!:      // sky: one line of the target table every 2 frames
        lda seen
        and #1
        bne !+
        jsr sky_step
!:      lda seen
        and #7
        bne !+
        ldx regi
        jsr step_color
        ldx regi
        inx
        cpx #6
        bcc !r+
        ldx #0
!r:     stx regi
        jsr star_step
!:      lda seen
        and #15
        bne !+
        jsr weather_step
!:      rts
}

next_phase: {
        lda phase
        clc
        adc #1
        and #3
        sta phase
        tax
        lda plen_l,x
        sta ptime
        lda plen_h,x
        sta ptime+1
        // colour RAM: new translation, repainted column by column
        lda phase
        asl
        asl
        asl
        asl
        asl
        tax
        lda #RING                       // no repaint during the copy
        sta rp
        ldy #0
!:      lda cr_day,x
        sta crmap,y
        inx
        iny
        cpy #32
        bne !-
        lda #0
        sta rp
        rts
}

// the sun crosses the sky during day + dusk, the moon during night + dawn
sun: {
        ldx phase
        lda sunl
        sec
        sbc sun_speed,x
        sta sunl
        bcs !+
        lda sunh
        bne !d+
        lda sunm
        beq !+                          // arrived: hidden behind the left border
        dec sunm
!d:     dec sunh
!:      lda sunm
        ora sunh
        bne !+
        lda phase                       // swap out of sight
        and #2
        beq !sunny+
        lda #115
        cmp sunp
        beq !+
        bne !go+
!sunny: lda #114
        cmp sunp
        beq !+
!go:    sta sunp
        lda #<340
        sta sunh
        lda #1
        sta sunm
!:      lda sunp
        cmp #115
        bne !+
        lda #1
        bne !set+
!:      lda wwant                       // pale sun behind the clouds
        beq !+
        lda wcount
        cmp #4
        lda #15
        bcc !set+
        lda skycur+72
        bne !set+
!:      lda sun_colors,x
!set:   sta sunc
        rts
}

sky_step: {
        lda wwant                       // overcast as soon as it is to rain or snow
        beq !+
        lda #4
!:      ora phase
        tax
        lda skyl,x
        sta lp
        lda skyh,x
        sta lp+1
        ldx skyi
        inx
        cpx #75
        bcc !+
        ldx #0
!:      stx skyi
        lda sky_order,x
        tay
        and #7
        cmp #3                          // badline: with the next line
        bne !+
        jsr copy
        iny
        jmp copy
!:      cmp #4
        bne copy
        dey
        jsr copy
        iny
copy:   cpy #83
        bcc !+
        cpy #94
        bcs !+
        lda (lp),y                      // lines 83-93 change together
        ldy #83
!l:     sta skycur,y
        iny
        cpy #94
        bne !l-
        dey                             // the caller may go on with the next line
        rts
!:      cpy #133
        bcs !haze+
        lda (lp),y
        sta skycur,y
        rts
!haze:  lda (lp),y
        ldy #133
!l:     sta skycur,y
        iny
        cpy #140
        bne !l-
        rts
}

// register X (0-5): biome colour seen in the light of the moment
step_color: {
        txa
        lsr
        tay                             // plane
        lda pbiome,y
        asl
        sta t0
        asl
        clc
        adc t0                          // * 6
        stx t0
        adc t0
        tay
        lda biome_regs,y
        sta t0
        lda phase
        asl
        asl
        asl
        asl
        ora t0
        tay
        lda light,y
        sta regs,x
        rts
}

star_step: {
        ldx stari
        inx
        cpx #NSTARS
        bcc !+
        ldx #0
!:      stx stari
        lda star_l,x
        sta lp
        lda star_h,x
        sta lp+1
        ldy #0
        lda #252
        ldx phase
        cpx #2
        bne !+
        ldx wwant
        bne !+
        lda stari
        and #1
        clc
        adc #253
!:      sta (lp),y
        rts
}

// weather of the biome at the middle of the screen
set_weather: {
        lda #0
        ldx pbiome
        bne !+
        lda #1                          // snow
!:      cpx #1
        bne !+
        lda wwant                       // forest: rain two times out of three, decided once
        cmp #2
        beq !+
        jsr rand
        cmp #170
        lda #0
        bcs !+
        lda #2
!:      sta wwant
        rts
}
weather_step: {
        lda pbiome
        cmp last_biome
        beq !+
        sta last_biome
        jsr set_weather
!:      ldx wwant
        beq !down+
        dex
        cpx wtype
        beq !up+
        lda wcount                      // snow <-> rain only when the sky is empty
        bne !down+
        stx wtype
!up:    lda wcount
        cmp #8
        beq !set+
        inc wcount
        bne !set+
!down:  lda wcount
        beq !set+
        dec wcount
!set:   ldx wcount
        lda wmasks,x
        sta wmask
        ldy #0                          // hidden sprites: image 255, blank
!:      lsr wmask
        lda #0
        bcs !v+
        lda #$ff
!v:     sta whide,y
        iny
        cpy #8
        bne !-
        ldx phase
        lda wtype
        beq !+
        lda rain_colors,x
        bne !c+
!:      lda snow_colors,x
!c:     sta wcolor
        lda wwant
        beq !+
        lda cloud_grey,x
        bne !s+
!:      lda cloud_colors,x
!s:     sta cloudc
        ldy #0                          // clouds and sun melt into the overcast sky, then leave their sprites
        lda wcount
        cmp #4
        bcc !+
        lda skycur+72
        sta cloudc
        lda wcount
        cmp #6
        bcc !+
        iny
!:      sty topw
        rts
last_biome: .byte 255
}

// ------------------------------------------------------------------ data
skyl:   .byte <sky0,<sky1,<sky2,<sky3,<sky4,<sky5,<sky6,<sky7
skyh:   .byte >sky0,>sky1,>sky2,>sky3,>sky4,>sky5,>sky6,>sky7
plen_l: .byte <1800,<700,<1400,<600
plen_h: .byte >1800,>700,>1400,>600
sun_speed: .byte 36,36,45,45
sun_colors: .byte 7,10,1,7
cloud_colors: .byte 1,10,11,10
cloud_grey: .byte 15,12,11,12
snow_colors: .byte 1,1,15,1
rain_colors: .byte 14,14,14,14
wmasks: .byte $00,$00,$08,$88,$8a,$9a,$da,$db,$df        // sprite 5 is the bird
wx0:    .byte <35,<185,<285,<85,<235,0,<135,<335     // 7 columns of 48 pixels, 50 apart
wx1:    .byte 0,0,1,0,0,0,0,1
// $D022, $D023 of the ground, of the hills, of the mountains
biome_regs:
        .byte 0,15,  0,12,  11,12        // snow
        .byte 0,13,  0,11,  11,12        // forest
        .byte 0,11,  0,13,  6,14         // meadow
        .byte 0,8,   0,9,   11,12        // autumn
        .byte 9,10,  9,8,   2,8          // desert
light:  .byte 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15
        .byte 0,1,2,4,4,5,6,7,8,9,10,11,4,12,4,10       // dusk
        .byte 0,3,9,14,6,11,11,12,11,0,4,11,12,11,12,14   // night
        .byte 0,1,2,4,4,5,6,7,8,9,10,11,4,12,4,10
// logical colour (0-7, 8 = window) -> multicolour colour RAM
cr_day:  .byte 8,9,10,11,12,13,14,15,8
        .fill 23,8
        .byte 8,9,10,12,12,13,14,15,15
        .fill 23,8
        .byte 8,11,10,14,14,14,14,12,15
        .fill 23,8
        .byte 8,9,10,12,12,13,14,15,15
        .fill 23,8
star_chars: .byte 0,0,0,$30,0,0,0,0,  0,0,0,0,0,$0c,0,0,  0,0,0,0,0,0,0,0
.var stx_ = List().add(2,5,9,11,14,17,19,22,25,27,30,33,36,38,4,8,13,21,24,29,32,35)
.var sty_ = List().add(1,3,0,2,3,1,0,2,3,0,1,3,0,2,0,2,0,3,1,2,0,1)
star_l: .fill NSTARS, <(SCR+sty_.get(i)*40+stx_.get(i))
star_h: .fill NSTARS, >(SCR+sty_.get(i)*40+stx_.get(i))
