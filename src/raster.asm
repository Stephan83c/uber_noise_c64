// ------------------------------------------------------------------ cycle-exact part of the picture: sky colours and seams
// Every sprite stays on all the time (hidden ones show a blank image), so each line always leaves the same number of
// cycles to the processor. The code locks on the beam, then counts: colours and charsets change in the border, never on screen.
// Cycles are for 50 Hz; Wait adds the 2 cycles of the longer 60 Hz line.
.macro Same(a,b) { .errorif floor(a/256) != floor(b/256), "branch across a page" }
wait_end:
        .fill 15, NOP
waits:  ldx is_pal
        beq !+
!:      beq !+
!:      rts
        :Same(wait_end,*-1)
        .fill 8, NOP                    // around a badline: 38 cycles from here, 41 at 60 Hz
wait_bad: ldx is_pal
        beq !+
!:      beq !+
!:      beq !+
!:      rts
        :Same(wait_bad,*-1)
.macro Wait(n) {                        // n cycles (20, 22 to 53), 2 more at 60 Hz. Changes X
        .errorif n<20 || n>53 || n==21, "wait: not possible"
        .if (mod(n,2)==1) bit $02
        jsr waits-(n-(mod(n,2)==1 ? 3 : 0)-20)/2
}
// lock on the beam: first read in line l, exact 3 lines later. a1-a3: cycles left to the processor by lines l, l+1, l+2.
// Ends 4 cycles after the processor gets line l+3
.macro Lock(l,a1,a2,a3) {
        lda #l
w:      cmp $d012
        bne w                           // 0-6 cycles late
        :Same(w,*-1)
        lda #l+1
        :Wait(a1-11)
        cmp $d012
        beq l1
        nop
        nop
l1:     :Same(l1-3,l1)
        lda #l+2                        // 0-3
        :Wait(a2-11)
        cmp $d012
        beq l2
        bit $02
l2:     :Same(l2-3,l2)
        lda #l+3                        // 0-1
        :Wait(a3-10)
        cmp $d012
        beq l3
        nop
l3:     :Same(l3-3,l3)
}
// All sprites but the bird are on from top to bottom: 44 cycles per line, 2 on a badline. The write of line y must start in
// cycle 53 of line y-1. Nothing can be written for the line after a badline: the skies have the same colour there.
.macro SkyLines(from,to,avails) {       // A = colour of line from. avails: cycles of the lines from-1, from...
        .for (var y=from;y<=to;y++) {
        .if (mod(y,8)!=4) {
        sta $d021
        .if (y<to) {
        .if (mod(y,8)==3) {
        jsr wait_bad-8                  // badline, then the line without a write
        lda skycur+y+2
        } else {
        .var n=avails.get(y-from)-8
        .if (y>=101 && y<=103) {        // next row of sprites: it follows this one without a gap
        ldy #135
        .var l=y==101 ? List().add(0,1,2) : (y==102 ? List().add(3,4) : List().add(6,7))
        .for (var i=0;i<l.size();i++) sty $d001+2*l.get(i)
        .eval n=n-2-4*l.size()
        }
        :Wait(n)
        lda skycur+y+1
        }
        }
        }
        }
}
.macro Rows(y) {                        // next row of rain or snow
        lda #y
        .for (var i=0;i<8;i++) .if (i!=5) sta $d001+2*i
}
.macro Below() {                        // lines 83-93: a single colour. Clouds and sun are over: the weather takes their sprites
        lda wxl
        sta $d000
        lda wxl+1
        sta $d002
        lda wxl+2
        sta $d004
        lda wmsb
        sta $d010
        :Rows(93)
        lda #$df
        sta $d017
        sta $d01d
        lda wptr
        ora whide
        sta SCR+$3f8
        lda wptr+1
        ora whide+1
        sta SCR+$3f9
        lda wptr+2
        ora whide+2
        sta SCR+$3fa
        lda wcolor
        sta $d027
        sta $d028
        sta $d029
        lda #$10
        ora fine+F
        sta $d016
}

// ---- line 70: sky colours, then the seam between mountains and hills
irq_b:  pha
        txa
        pha
        tya
        pha
        lda #$ff
        sta $d019
        lda $d012
        cmp #72
        bcc !+
        inc late_irq
        lda skycur+83
        sta $d021
        jmp below
!:      lda topn
        beq dry
        jmp wet
        // clouds and sun: sprite 0 ends on line 72, 2 on line 75, 1 on line 79
dry:    :Lock(72,44,46,46)
        lda skycur+77
        :Wait(38)
        :SkyLines(77,83,List().add(46,46,46,46,51,51,50))
below:  :Below()
        :Lock(88,50,50,50)
        lda skycur+94
        :Wait(46)
        :Wait(44)
        jmp ridge
        // the weather has all the sprites
.align $100
wet:    :Lock(72,44,44,44)
        lda skycur+77
        ldx is_pal                      // 35 cycles, 39 at 60 Hz
        beq w1
w1:     :Same(w1-1,w1)
        bit $02
        jsr wait_bad-2
        :SkyLines(77,83,List().add(44,44,44,44,44,44,44))
        lda #93
        .for (var i=0;i<8;i++) .if (i!=5) sta $d001+2*i
        lda #$10
        ora fine+F
        sta $d016
        :Lock(88,44,44,44)
        lda skycur+94
        bit $02                         // 79 cycles, 85 at 60 Hz
        jsr wait_bad-8
        jsr wait_bad-8
ridge:
        .var a44=List()
        .for (var i=0;i<60;i++) .eval a44.add(44)
        :SkyLines(94,133,a44)
        // lines 133-138: only haze on both sides of the seam
        lda #$10
        ora fine+M
        tay
        :Wait(38)
        :Wait(44)
        :Wait(44)
        :Wait(44)
        :Wait(38)
        sty $d016                       // border before line 138
        ldy regs+2
        sty $d022
        ldy regs+3
        :Wait(26)
        lda #$62
        sta $d018                       // border before line 139
        sty $d023
        :Rows(177)
        lda #180
        sta $d012
        lda #<irq_c
        sta $fffe
        lda #>irq_c
        sta $ffff
        lda #$ff                        // forget a request raised while waiting: otherwise a late interrupt
        sta $d019                       // makes them follow one another for ever and the main loop starves
        jsr shift_mid16
        jmp irq_end

.align $100
// ---- line 180: seam between hills and ground, then music
irq_c:  pha
        txa
        pha
        tya
        pha
        lda #$ff
        sta $d019
        lda #$10
        ora fine+G
        tay
        :Lock(182,44,44,44)
        :Wait(38)
        sty $d016                       // border before line 186: a single colour, the base of the hills
        ldy regs+3                      // = the background of the ground
        sty $d021
        ldy regs
        sty $d022
        :Wait(22)
        lda #$60
        sta $d018                       // border before line 187
        lda regs+1
        sta $d023
        :Rows(219)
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
!:      jmp irq_end
