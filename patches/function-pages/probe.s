; Simulator-only tools. Never part of the installed code. Count SELECT on
; the press edge; DRAW copies only the six-byte label supplied by this tool.
	.h8300sx
	.text
	.macro tool name, id, label
	.global _\name
_\name:
	mov.b #\id, r3l
	mov.l #label_\name, er2
	bra handle
	.section .rodata
label_\name:
	.byte 5
	.ascii "\label"
	.text
	.endm
	tool sweep, 1, SWEEP
	tool qtune, 2, QTUNE
handle:
	cmp.b #0, r0l
	beq draw
	mov.b r3l, @probe_selected:24
	mov.b @probe_calls:24, r0l
	inc.b r0l
	mov.b r0l, @probe_calls:24
	rts
draw:
	mov.b #6, r0l
.Lbyte:
	mov.b @er2+, r0h
	mov.b r0h, @er1
	adds #1, er1
	dec.b r0l
	bne .Lbyte
	rts
