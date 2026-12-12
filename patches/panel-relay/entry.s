; MAIN 01-10, nonreturning PANEL update mode only. Enter by JMP once
; after both stock SCI initializers. No call frame or persistent scratch.
.h8300sx
.text
.global relay_entry

; Each channel has byte indices and 256 slots (one left empty). Wrap is
; modulo 256 by construction. Stack: four indices, host ring, reply ring.
; ER0..2 are temporary within a pass; no state is live across a stock call.
; Never spin on TDRE. Read SSR before RDR/TDR; clear only the serviced
; flag, like the stock poller. A receive fault or full queue is terminal.
.macro pump src,dst,wr,rd,base
    ; Check errors and RDRF on the same sample. Defer later arrivals.
    mov.b @\src:32,r2h
    mov.b r2h,r2l
    and.b #0x38,r2l
    bne stop:16
    btst #6,r2h
    beq .Lout\@
    sub.l er0,er0
    mov.b @(\wr:16,er7),r0l
    mov.b r0l,r1l
    inc.b r1l
    mov.b @(\rd:16,er7),r1h
    cmp.b r1h,r1l
    beq stop:16
    add.l er7,er0
    mov.b @\src+1:32,r2l
    bclr #6,@\src:32
    mov.b r2l,@(\base:16,er0)
    mov.b r1l,@(\wr:16,er7)
.Lout\@:
    btst #7,@\dst:32
    beq .Ldone\@
    sub.l er0,er0
    mov.b @(\rd:16,er7),r0l
    mov.b @(\wr:16,er7),r1h
    cmp.b r1h,r0l
    beq .Ldone\@
    mov.b r0l,r1l
    inc.b r1l
    add.l er7,er0
    mov.b @(\base:16,er0),r2l
    mov.b r2l,@\dst-1:32
    bclr #7,@\dst:32
    mov.b r1l,@(\rd:16,er7)
.Ldone\@:
.endm
relay_entry:
    sub.l #516,er7
    sub.l er0,er0
    mov.l er0,@er7
loop:
    jsr @power_button_task:24
    jsr @scheduler_update_ticks:24
    pump 0xfffe94,0xfff604,0,1,4
    pump 0xfff604,0xfffe94,2,3,260
    bra loop:16
stop:
    add.l #516,er7
    jmp @receive_error:24
