// ------------------------------------------------------------------ music: calm, in a major key, drawn at random
// 7 frames per step, 16 steps per bar. Form A A B A, a new B then a new A every time round.
// Voice 1 bass (and a light shaker), voice 2 harp, voice 3 flute (triangle) with vibrato and echo.
.const TEMPO=7
mus_init: {
        ldx #95
!:      lda is_pal
        bne !pal+
        lda ntscl,x
        sta freql,x
        lda ntsch,x
        jmp !n+
!pal:   lda pall,x
        sta freql,x
        lda palh,x
!n:     sta freqh,x
        dex
        bpl !-
        ldx #$18
        lda #0
!:      sta $d400,x
        dex
        bpl !-
        lda #$1f                        // low-pass, full volume
        sta $d418
        lda #$33                        // bass and harp through the filter
        sta $d417
        jsr rand
        and #7
        sta mkey
        lda #1
        sta mjob
        jsr mus_compose
        lda #2
        sta mjob
        jsr mus_compose
        lda #15
        sta mstep
        sta mbar                        // the first step starts bar 0
        lda #255
        sta mloop
        lda #TEMPO
        sta mtick
        rts
}

// ---- composer, in the main loop
mus_compose: {
        lda mjob
        bne !+
        rts
!:      ldy #0
        sty mjob
        lsr                             // 1 -> 0, 2 -> 1
        tax
        lda sec_start,x                 // 0 or 64
        sta cpos
        // chords
        jsr rand
        and #7
        asl
        asl
        tay
        txa
        asl
        asl
        tax
        .for (var i=0;i<4;i++) {
        lda progs+i,y
        sta prog+i,x
        }
        lda sec_chord-0,x
        sta cend
        jsr rand
        and #7
        sta crhythm
        jsr rand
        and #7
        sta crhythm+1
        lda #4
        sta mdeg
        lda #0
        sta cbar
!bar:   lda cbar
        clc
        adc cend
        tay
        lda prog,y
        sta cchord
        lda cbar                        // rhythms: a b a end
        cmp #3
        bne !+
        jsr rand
        and #3
        clc
        adc #8
        bne !r+
!:      and #1
        tay
        lda crhythm,y
!r:     asl
        tay
        lda rhythms,y
        sta crh
        lda rhythms+1,y
        sta crl
        ldx #0
!step:  lda cbar                        // bars 0 and 2 share their movements: the motif comes back
        cmp #2
        beq !+
        jsr rand
        and #7
        tay
        lda moves,y
        sta delta,x
!:      lda #0
        asl crl
        rol crh
        bcc !put+
        lda mdeg
        clc
        adc delta,x
        bpl !+
        lda #2
!:      cmp #10
        bcc !+
        sbc #4
!:      sta mdeg
        txa
        and #7
        bne !weak+
        jsr chord_tone
        jmp !ok+
!weak:  ldy mdeg                        // avoid the 4th and the 7th of the key in passing
        lda passing,y
        sta mdeg
!ok:    ldy mdeg
        iny
        tya
!put:   ldy cpos
        sta melody,y
        inc cpos
        inx
        cpx #16
        bne !step-
        inc cbar
        lda cbar
        cmp #4
        beq *+5
        jmp !bar-
        rts
// nearest degree of the chord, upwards
chord_tone: lda mdeg
!t:     sec
        sbc cchord
        bcs !+
        adc #7
!:      cmp #7
        bcc !+
        sbc #7
!:      tay
        lda in_chord,y
        bne !yes+
        inc mdeg
        lda mdeg
        bne !t-
!yes:   lda mdeg
        cmp #10
        bcc !+
        sbc #7
        sta mdeg
!:      rts
}
sec_start: .byte 0,64
sec_chord: .byte 0,0,0,0,4

// ---- player, 50 calls per second
mus_irq: {
        lda is_pal
        bne !+
        dec nskip                       // 60 Hz: one call in six skipped
        bpl !+
        lda #5
        sta nskip
        rts
!:      dec mtick
        beq !step+
        lda mtick
        cmp #2
        bne !+
        jsr release
!:      jmp sound
!step:  lda #TEMPO
        sta mtick
        inc mstep
        lda mstep
        and #15
        sta mstep
        bne !play+
        inc mbar
        lda mbar
        and #15
        sta mbar
        bne !+
        inc mloop
!:      ldx mbar
        cpx #4                          // B is rewritten during the second A, A during B
        bne !+
        lda mloop
        beq !+
        lda #2
        sta mjob
!:      cpx #9
        bne !+
        lda mloop
        and #1
        beq !+
        lda #1
        sta mjob
!:      lda form,x
        sta msec
        txa
        and #3
        ldy msec
        beq !+
        ora #4
!:      tay
        lda prog,y
        sta mchord
!play:  // bass
        ldx mstep
        lda mbar
        and #1
        beq !+
        txa
        ora #16
        tax
!:      lda bass_pat,x
        beq !harp+
        cmp #4
        bne !note+
        lda mloop                       // shaker, after the introduction
        bne !sh+
        lda mbar
        cmp #4
        bcc !harp+
!sh:    lda #$d0
        sta $d401
        lda #$01
        sta $d405
        lda #$00
        sta $d406
        lda #$81
        sta $d404
        lda #$80
        sta bage
        bne !harp+
!note:  tay
        lda bass_deg-1,y
        clc
        adc mchord
        tax
        lda scale,x
        clc
        adc mkey
        adc #19
        tax
        lda freql,x
        sta bfl
        lda freqh,x
        sta bfh
        lda #0
        sta bage
        lda #$09
        sta $d405
        lda #$8a
        sta $d406
        lda #$41
        sta $d404
!harp:  // broken chords, one note every 2 steps
        lda mstep
        lsr
        bcs !lead+
        and #7
        tax
        lda mbar
        and #2
        beq !+
        txa
        ora #8
        tax
!:      lda harp_pat,x
        clc
        adc mchord
        tax
        lda scale,x
        clc
        adc mkey
        adc #31
        tax
        lda freql,x
        sta $d407
        lda freqh,x
        sta $d408
        lda #$0a
        sta $d40c
        lda #$09
        sta $d40d
        lda #$41
        sta $d40b
!lead:  jsr lead_note
        beq sound
        tax
        lda scale-1,x
        clc
        adc mkey
        adc #55
        tax
        lda freql,x
        sta lfl
        lda freqh,x
        sta lfh
        lda #0
        sta lage
        lda #$48
        sta $d413
        lda #$a9
        sta $d414
        lda #$11
        sta $d412
// every frame
sound:  lda bage
        bmi !b+
        inc bage
        lda bfl
        sta $d400
        lda bfh
        sta $d401
        lda bage
        cmp #26
        bne !b+
        lda #$40
        sta $d404
!b:     lda pwm                         // slow movement of the pulses and of the filter
        clc
        adc #5
        sta pwm
        bcc !+
        inc harpp
!:      lda harpp
        and #15
        cmp #8
        bcc !+
        eor #15
!:      tax
        lda pwm
        sta $d402
        sta $d409
        txa
        lsr
        clc
        adc #3
        sta $d403
        adc #1
        sta $d40a
        inc filt
        bne !+
        inc filt+1
!:      lda filt+1
        lsr
        lda filt
        ror
        bpl !+
        eor #$ff
!:      lsr
        clc
        adc #58
        sta $d416
        // flute
        lda lage
        cmp #90
        bcs !end+
        inc lage
        ldx #$10
        cmp #30
        beq !gate+
        cmp #62
        beq !gate+
        ldx #$25                        // echo: the same note, softer and softer
        ldy #$48
        cmp #42
        beq !echo+
        ldy #$27
        cmp #68
        bne !vib+
!echo:  stx $d413
        sty $d414
        ldx #$11
!gate:  stx $d412
!vib:   ldy lfl
        ldx lfh
        lda lage
        cmp #16
        bcc !out+
        lda frame
        lsr
        and #7
        tay
        lda vib,y
        beq !zero+
        bmi !minus+
        lda lfh                         // + 3 to 4 cents
        lsr
        clc
        adc lfl
        tay
        bcc !out+
        inx
        bcs !out+
!minus: lda lfh
        lsr
        sta i1
        lda lfl
        sec
        sbc i1
        tay
        bcs !out+
        dex
        jmp !out+
!zero:  ldy lfl
!out:   sty $d40e
        stx $d40f
!end:   rts
// A = degree + 1 of the melody at this step, 0 = nothing (the first 4 bars are an introduction)
lead_note: lda mloop
        bne !+
        lda mbar
        cmp #4
        bcs !+
        lda #0
        rts
!:      lda mbar
        and #3
        asl
        asl
        asl
        asl
        ora msec
        ora mstep
        tax
        lda melody,x
        rts
// 2 frames before a step: let go of the notes that are about to be replaced
release: lda mstep
        and #1
        beq !+
        lda #$40
        sta $d40b
!:      ldx mstep
        inx
        txa
        and #15
        beq !cut+                       // a bar begins with a bass
        tax
        lda mbar
        and #1
        beq !+
        txa
        ora #16
        tax
!:      lda bass_pat,x
        beq !l+
!cut:   lda #$40
        sta $d404
!l:     inc mstep
        lda mstep
        cmp #16
        bcs !skip+
        jsr lead_note
        beq !skip+
        lda #$10
        sta $d412
!skip:  dec mstep
        rts
}

form:   .byte 0,0,0,0, 0,0,0,0, 64,64,64,64, 0,0,0,0
progs:  .byte 0,4,5,3,  0,5,3,4,  0,2,3,4,  5,3,0,4,  3,4,2,5,  0,3,0,4,  1,4,0,5,  3,0,4,5
scale:  .fill 28, floor(i/7)*12 + List().add(0,2,4,5,7,9,11).get(mod(i,7))
bass_deg: .byte 0,4,7
bass_pat: .byte 1,0,0,0, 4,0,1,0, 2,0,0,0, 4,0,2,0
        .byte 1,0,0,0, 4,0,1,0, 3,0,0,0, 4,0,2,4
harp_pat: .byte 0,4,7,9, 11,9,7,4,  0,4,9,7, 11,7,9,4
moves:  .byte 1,255,2,254,1,255,0,3
in_chord: .byte 1,0,1,0,1,0,0
passing: .byte 0,1,2,4,4,5,7,7,8,9
rhythms: .byte %10001000,%10001000, %10000010,%10001000, %10001010,%10000000, %10100010,%10000000
        .byte %10000000,%10100010, %00001000,%10001010, %10010010,%10000000, %10001000,%10100000
        .byte %10000000,%00000000, %10001000,%00000000, %10000000,%10000000, %10100000,%10000000
vib:    .byte 0,1,1,1,0,255,255,255
.function fr(n,clk) { .return min(65535, round(16.3516*pow(2,n/12)*16777216/clk)) }
pall:   .fill 96, <fr(i,985248)
palh:   .fill 96, >fr(i,985248)
ntscl:  .fill 96, <fr(i,1022727)
ntsch:  .fill 96, >fr(i,1022727)
