// ------------------------------------------------------------------ first page: what it is, how to use it
// VIC bank 0: screen $0400, copy of the ROM font at $3000 (title in double size from char 128), sprites at $2E00.
// The first screen of the landscape is computed while the page is being read.
.const PAGE=$0400
.const FONT=$3000
.macro Text(row,text,color) {
        ldx #text.size()-1
!:      lda txt,x
        sta PAGE+row*40+floor((40-text.size())/2),x
        lda #color
        sta COL+row*40+floor((40-text.size())/2),x
        dex
        bpl !-
        jmp !+
txt:    .text text
!:
}
intro: {
        // font
        lda #$33
        sta $01
        ldx #0
!:      .for (var p=0;p<8;p++) {
        lda $d000+p*256,x
        sta FONT+p*256,x
        }
        inx
        bne !-
        lda #$35
        sta $01
        lda #' '
!:      .for (var p=0;p<4;p++) sta PAGE+p*250,x
        inx
        cpx #250
        bne !-
        jsr big_title
        :Text(4,"A NEW RANDOM WORLD EVERY TIME",1)
        :Text(5,"SNOW, FOREST, MEADOW, AUTUMN, DESERT",1)
        :Text(6,"RAIN AND SNOWFALL, DAY AND NIGHT",1)
        :Text(7,"TERRAIN SHAPED WITH UBER NOISE",1)
        :Text(8,"MUSIC COMPOSED WHILE YOU LISTEN",1)
        :Text(10,"HOW TO USE",7)
        :Text(11,"SPACE      NEXT TIME OF DAY ",1)
        :Text(12,"RUN/STOP   BACK TO THIS PAGE",1)
        :Text(14,"PAL, 50 HZ DETECTED, NO TURBO NEEDED",3)
        :Text(16,"PRESS SPACE TO START",7)
        :Text(23,"BY STEPHAN - 2026",15)
        :Text(24,"MADE WITH THE HELP OF CLAUDE",12)
        lda is_pal
        bne !+
        ldx #9
!n:     lda ntsc_text,x
        sta PAGE+14*40+2,x
        dex
        bpl !n-
!:      // decor
        ldx #7
!:      lda s_ptr,x
        sta PAGE+$3f8,x
        lda s_col,x
        sta $d027,x
        dex
        bpl !-
        ldx #15
!:      lda s_pos,x
        sta $d000,x
        dex
        bpl !-
        lda #%10010000
        sta $d010
        lda #$ff
        sta $d017
        sta $d01d
        sta $d015
        lda #0
        sta $d01b
        sta $d01c
        sta blank
        sta icol
        lda #$1c
        sta $d018
        lda #$08
        sta $d016
        lda $dd00
        ora #3                          // VIC bank 0
        sta $dd00
        lda #<irq_top
        sta $fffe
        lda #>irq_top
        sta $ffff
        lda #<nmi
        sta $fffa
        lda #>nmi
        sta $fffb
        lda #46
        sta $d012
        lda #$1b
        sta $d011
        lda #1
        sta $d01a
        sta $d019
        cli
        jsr init
!loop:  jsr step
        lda space_hit
        beq !loop-
        lda #0
        sta space_hit
!:      lda icol
        cmp #40
        beq !+
        jsr column
        jmp !-
!:      // page off, the music goes on
        lda #1
        sta blank
        lda #$0b
        sta $d011
        lda #0
        sta $d015
        rts
step:   jsr mus_compose
        inc alive
        lda frame                       // blinking line
        and #32
        beq !+
        lda #0
        beq !b+
!:      lda #4
!b:     ldx #19
!:      sta COL+16*40+10,x
        dex
        bpl !-
        lda icol
        cmp #40
        bcs !+
column: ldx #G
        jsr draw_column
        ldx #M
        jsr draw_column
        ldx #F
        jsr draw_column
        inc icol
!:      rts

big_title: {                            // char i of the title -> chars 128+4i: left top, left bottom, right top, right bottom
        ldx #0
        lda #<(FONT+128*8)
        sta chp
        lda #>(FONT+128*8)
        sta chp+1
!char:  stx t0
        lda title,x
        sta sp
        lda #0
        sta sp+1
        .for (var i=0;i<3;i++) {
        asl sp
        rol sp+1
        }
        lda sp+1
        clc
        adc #>FONT
        sta sp+1
        lda #0
        sta t1
!row:   ldy t1
        lda (sp),y
        pha
        lsr
        lsr
        lsr
        lsr
        tax
        tya
        asl
        tay
        lda wide,x
        sta (chp),y
        iny
        sta (chp),y
        pla
        and #15
        tax
        tya
        clc
        adc #15
        tay
        lda wide,x
        sta (chp),y
        iny
        sta (chp),y
        inc t1
        lda t1
        cmp #8
        bne !row-
        lda chp
        clc
        adc #32
        sta chp
        bcc !+
        inc chp+1
!:      // on screen
        lda t0
        asl
        tay                             // column
        asl
        ora #128
        sta PAGE+1*40+3,y
        clc
        adc #1
        sta PAGE+2*40+3,y
        adc #1
        sta PAGE+1*40+4,y
        adc #1
        sta PAGE+2*40+4,y
        lda #7
        sta COL+1*40+3,y
        sta COL+1*40+4,y
        lda #10
        sta COL+2*40+3,y
        sta COL+2*40+4,y
        ldx t0
        inx
        cpx #17
        beq !+
        jmp !char-
!:      rts
}
title:  .text "ENDLESS LANDSCAPE"
wide:   .fill 16, ((i&8)*24)|((i&4)*12)|((i&2)*6)|((i&1)*3)
ntsc_text: .text "NTSC 60 HZ"
// house, its lit windows, five fir trees, the sun
s_ptr:  .byte 184,185,186,186,186,186,186,187
s_col:  .byte 0,7,0,0,0,0,0,7
s_pos:  .byte 200,189, 200,189, 24,189, 62,189, <296,189, 120,189, 154,189, <262,184
}
// sky of the page, then the ground
irq_top: pha
        txa
        pha
        tya
        pha
        lda #$ff
        sta $d019
        lda blank
        bne !skip+
        lda #6                          // only three writes: every write to $D021 can leave a grey dot
        sta $d021
        ldx #126
        lda #4
!:      cpx $d012
        bne !-
        sta $d021
        ldx #176
        lda #10
!:      cpx $d012
        bne !-
        sta $d021
!skip:  lda #231
        sta $d012
        lda #<irq_low
        sta $fffe
        lda #>irq_low
        sta $ffff
        lda #$ff                        // forget a request raised while waiting: otherwise a late interrupt
        sta $d019                       // makes them follow one another for ever and the main loop starves
        jmp irq_end
irq_low: pha
        txa
        pha
        tya
        pha
        lda #$ff
        sta $d019
        lda #232
!:      cmp $d012
        bne !-
        lda #0
        sta $d021
        lda #46
        sta $d012
        lda #<irq_top
        sta $fffe
        lda #>irq_top
        sta $ffff
        lda #$ff                        // forget a request raised while waiting: otherwise a late interrupt
        sta $d019                       // makes them follow one another for ever and the main loop starves
        inc frame
        jsr mus_irq
        jsr scan_keys
        jmp irq_end
.errorif * > $4000, "introduction too long"
