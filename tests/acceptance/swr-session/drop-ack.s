; Simulate a one-way link interruption. Withhold ACKs while the last
; displayed grid is a replay with six or more samples. As soon as PANEL
; replaces that grid, acknowledgements flow again.
	.h8300sx
	.text
	.global _drop_ack
_drop_ack:
	mov.l er1, @-er7
	mov.l @grid+3:24, er1
	cmp.l #0x53494d31, er1
	bne .Lsend
	mov.b @grid+65+41:24, r1l
	cmp.b #6, r1l
	blo .Lsend
	mov.l @er7+, er1
	rts
.Lsend:
	mov.l @er7+, er1
	jmp @0x967e:24
