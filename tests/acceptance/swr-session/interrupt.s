; Only for the fault and overlay scenarios. On the first DRAW_PAGE
; after six points, present one interruption to the unmodified subscriber.
	.h8300sx
	.text
	.global _interrupt
_interrupt:
	cmp.b #2, r0l
	bne .Ltool
	stm.l er0-er3, @-er7
	mov.l @lease:24, er0
	beq .Ldone
	jsr @inspect:24
	cmp.l #2, er0
	bne .Ldone
	mov.b @(41,er1), r0l
	cmp.b #6, r0l
	blo .Ldone
	mov.l #scenario, er0
	cmp.b #1, r0l
	bne .Lwarning
	mov.b #7, r0l               ; synthetic fault, not a hardware signal
	jsr @0x48220:24             ; lifecycle: request global cancellation
	bra .Ldone
.Lwarning:
	; Common block byte 7 selects the center toast at bytes 124..151.
	bset #0, @overlays:24
	mov.l #overlays+117, er1
	mov.l #warning, er2
	mov.b #28, r0l
.Lcopy:
	mov.b @er2+, r0h
	mov.b r0h, @er1
	adds #1, er1
	dec.b r0l
	bne .Lcopy
.Ldone:
	ldm.l @er7+, er0-er3
.Ltool:
	jmp @_sweep:24
	.section .rodata
warning:
	.ascii "SIM WARNING   REPLAY STOPPED"
