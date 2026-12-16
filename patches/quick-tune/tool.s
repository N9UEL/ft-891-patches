; MODS slot 1. SELECT asks Function Pages 0.4 to close F-LIST. Only the
; synchronous RUN_RX or SHORTCUT callback can start a tune.
	.h8300sx
	.text
	.global _qt_tool
	.equ RUN_RX, 7
	.equ SHORTCUT, 8

_qt_tool:
	cmp.b #0, r0l
	bne .Lselect
	mov.l #label, er2
	mov.b #6, r0l
.Llabel:
	mov.b @er2+, r0h
	mov.b r0h, @er1
	adds #1, er1
	dec.b r0l
	bne .Llabel
	rts
.Lselect:
	cmp.b #1, r0l
	bne .Lrun
	mov.w #0x5258, r0            ; RX
	rts
.Lrun:
	mov.w @tx_abi:24, r1
	cmp.w #0x5401, r1
	bne .Lno
	cmp.b #SHORTCUT, r0l
	bne .Lgrid
	mov.w #0x0104, r0           ; older buses reject the new operation
	jmp @tx_call:24
.Lgrid:
	cmp.b #RUN_RX, r0l
	bne .Lno
	mov.w #0x0101, r0           ; Quick Tune: guarded start
	jmp @tx_call:24
.Lno:
	sub.w r0, r0
	rts

	.section .rodata
label: .byte 5
	.ascii "QTUNE"
