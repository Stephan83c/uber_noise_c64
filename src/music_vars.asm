mtick:  .byte 0
mstep:  .byte 0
mbar:   .byte 0                 // 0..15 in the form A A B A
mloop:  .byte 0
mkey:   .byte 0
mchord: .byte 0
msec:   .byte 0                 // section being played: 0 A, 16 bars... 64 = B
mjob:   .byte 0                 // section to compose: 0 none, 1 A, 2 B
nskip:  .byte 0
melody: .fill 128,0             // A, B: 4 bars of 16 steps, degree + 1
prog:   .fill 8,0
delta:  .fill 16,0
lage:   .byte 0
lvol:   .byte 0
lfl:    .byte 0
lfh:    .byte 0
bage:   .byte 0
bfl:    .byte 0
bfh:    .byte 0
harpp:  .byte 0
pwm:    .byte 0
filt:   .word 0
mdeg:   .byte 0
cbar:   .byte 0
cpos:   .byte 0
crh:    .byte 0
crl:    .byte 0
cchord: .byte 0
crhythm: .fill 2,0
cend:   .byte 0
freql:  .fill 96,0
freqh:  .fill 96,0
