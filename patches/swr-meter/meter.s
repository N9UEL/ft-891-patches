; Register-only MAIN SWR math. No I/O, callbacks or mutable state.
; r0l forward, r1l reflected. Clobber er0-er2, CCR. Return floor in
; r0l and ceiling in r0h (tenths); both bytes agree on errors.
	.h8300sx
	.text
	.align 2
	.global _swr_sample
	.global _swr_corrected
_swr_sample:
	bra .Lraw:8
_swr_corrected:
	; ATAS compatibility: already corrected byte, clamp high to 99.
	cmp.b #10, r0l
	blo .Linvalid:8
	extu.w r0
	extu.w r1
	bsr .Lratio:8
	cmp.b #254, r0l
	bne .Ldone:8
	mov.w #0x6363, r0
.Ldone:
	rts
.Lraw:
	; r2h = 1 only for a qualified pair, r2l = Q7 band correction.
	cmp.b #1, r2h
	bne .Linvalid:8
	cmp.b #10, r0l
	blo .Linvalid:8
	cmp.b #255, r0l
	beq .Linvalid:8
	cmp.b #255, r1l
	beq .Linvalid:8
	cmp.b #0, r2l
	beq .Linvalid:8
	cmp.b #255, r2l
	beq .Linvalid:8
	mulxu.b r2l, r1
	mov.b #128, r2l
	mulxu.b r2l, r0
.Lratio:
	; Keep the fractional correction. For R < F <= 32512 the sum
	; fits a word. Reject values above 9.9 before a possible divide
	; overflow (the difference can be as small as one Q7 unit).
	cmp.w r0, r1
	bhs .Lhigh:8
	mov.w r0, r2
	sub.w r1, r2
	add.w r1, r0
	mov.w #10, r1
	mulxu.w r1, er0
	mov.w #99, r1
	mulxu.w r2, er1
	cmp.l er1, er0
	bhi .Lhigh:8
	divxu.w r2, er0
	mov.b r0l, r0h
	mov.w e0, r1
	beq .Ldone:8
	inc.b r0h
	rts
.Lhigh:
	mov.w #0xfefe, r0
	rts
.Linvalid:
	mov.w #0xffff, r0
	rts
