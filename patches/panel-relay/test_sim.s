; Flat-memory H8SX gate: exercise the real pumps with stubbed stock calls.
; No UART side effects here. Force both rings across wrap at the same time,
; then stall both destinations. The 256th pending byte must stop the relay.
.h8300sx
.text
.global _main, power_button_task, scheduler_update_ticks, receive_error
_main:
    mov.l er7,er6
    sub.l er3,er3
    sub.l er4,er4
    sub.l er5,er5
    jmp @relay_entry:24

power_button_task:
    inc.l #1,er3
    rts

scheduler_update_ticks:
    inc.l #1,er4
    cmp.l er4,er3
    bne fail:16
    mov.l er6,er0
    sub.l #520,er0               ; queues and this return address
    cmp.l er0,er7
    bne fail:16
    cmp.l #1,er4
    beq inject
    cmp.l #257,er4
    bhi inject
    ; Last host byte in SCI5 TDR; its complement in SCI4 TDR.
    mov.b @0xfff603:32,r0l
    cmp.b r5l,r0l
    bne fail:16
    mov.b @0xfffe93:32,r0l
    not.b r0l
    cmp.b r5l,r0l
    bne fail:16
inject:
    inc.b r5l
    mov.b r5l,@0xfffe95:32
    mov.b r5l,r0l
    not.b r0l
    mov.b r0l,@0xfff605:32
    mov.b #0xc0,r0l
    cmp.l #256,er4
    bls ready
    mov.b #0x40,r0l              ; RDRF, no TDRE
ready:
    mov.b r0l,@0xfffe94:32
    mov.b r0l,@0xfff604:32
    rts

receive_error:
    cmp.l er6,er7
    bne fail
    cmp.l #512,er4
    bne fail
    sub.b r0l,r0l
    rts
fail:
    mov.l er6,er7
    mov.b #1,r0l
    rts
