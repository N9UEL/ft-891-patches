; Test image only. Inert foreground subscriber in slot 1, immediately
; after scratch-bus. Last four bytes before scope are test counters.
	.h8300sx
	.text
	.global _probe
	.equ init_count, 0xff90fc
	.equ stage, 0xff90fd
	.equ ticks, 0xff90fe
	.equ acquire, 0x48400
	.equ inspect, 0x48404
	.equ confirm, 0x4840c
	.equ cancel, 0x48220
	.macro check value
	cmp.l #\value, er0
	bne .Lerror:16
	.endm
_probe:
	cmp.b #0, r0l
	beq .Linit
	cmp.b #1, r0l
	beq .Ltick
	cmp.b #7, r0h
	bne .Lerror:16
	cmp.b #2, r0l
	beq .Lcancel:16
	bra .Lcleanup:16
.Linit:
	mov.b @init_count:24, r0l
	inc.b r0l
	mov.b r0l, @init_count:24
	mov.l #1, er0
	mov.l #44, er1
	mov.l #3, er2
	jsr @acquire:24
	check 0x101
	mov.b #1, r0l
	bra .Lstore:16
.Ltick:
	mov.w @ticks:24, r1
	inc.w #1, r1
	mov.w r1, @ticks:24
	mov.b @stage:24, r0l
	cmp.b #5, r0l
	beq .Lrestart:16
	cmp.b #1, r0l
	bne .Lreturn:16
	cmp.w #3, r1
	blo .Lreturn:16
	mov.l #0x101, er0
	jsr @inspect:24
	check 3
	cmp.b #255, r2l
	bne .Lerror:16
	mov.l #0x101, er0
	jsr @confirm:24
	check 1
	mov.l #2, er0
	mov.l #96, er1
	mov.l #500, er2
	jsr @acquire:24
	check 0x202
	mov.b #7, r0l
	jsr @cancel:24
	mov.b #2, r0l
	bra .Lstore:16
.Lcancel:
	mov.b @stage:24, r0l
	cmp.b #2, r0l
	bne .Lerror:16
	mov.l #0x202, er0
	jsr @inspect:24
	check 3
	cmp.b #7, r2l
	bne .Lerror:16
	mov.b #3, r0l
	bra .Lstore:16
.Lcleanup:
	mov.b @stage:24, r0l
	cmp.b #3, r0l
	bne .Lerror:16
	mov.l #0x202, er0
	jsr @confirm:24
	check 1
; A completed cleanup isn't permission to start work in that callback.
	mov.b #5, r0l
	bra .Lstore
.Lrestart:
	mov.l #1, er0
	mov.l #96, er1
	mov.l #65535, er2
	jsr @acquire:24
	check 0x301
	mov.l #0x101, er0
	jsr @inspect:24
	check 0
	mov.l #0x301, er0
	jsr @inspect:24
	check 2
	mov.b #96, r2l
	mov.b #0xa5, r0l
.Lfill:
	mov.b r0l, @er1
	adds #1, er1
	dec.b r2l
	bne .Lfill
	mov.b #4, r0l
	bra .Lstore
.Lerror:
	mov.b #0xff, r0l
.Lstore:
	mov.b r0l, @stage:24
.Lreturn:
	rts
