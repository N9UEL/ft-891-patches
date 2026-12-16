	.h8300sx
	.text
	.global _clock, _first, _second
; Deliberately age outside the display path, even with no usable slots.
_clock:
	cmp.b #1, r0l
	bne .Lexit
	mov.b #100, r0l
	btst #7, @wait_flags:24
	bne .Lstore
	mov.b @count:24, r0l
	beq .Lexit
	dec.b r0l
.Lstore:
	mov.b r0l, @count:24
.Lexit:
	rts
_first:
	mov.b r0l, r0l
	bne .Loff
	mov.b @count:24, r0l
	beq .Loff
	mov.l #0xc0535752, er0
	mov.l #0xc0312e35, er1
	mov.l er1, er2
	rts
_second:
	mov.b r0l, r0l
	bne .Loff
	mov.b @count:24, r0l
	beq .Loff
	mov.l #0xc0545354, er0
	sub.l er1, er1
	rts
.Loff:
	sub.l er0, er0
	rts
