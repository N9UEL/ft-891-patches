; R1 = already decoded owner:operation. Z set only for the expected
; debounced matrix (ER0). Keep the original MULTI path narrow.
	.h8300sx
	.text
	.global txb_start_keys
txb_start_keys:
	cmp.b #2, r1h
	beq .Lreleased
	cmp.b #4, r1l
	beq .Lletter
	cmp.l #0x01000000, er0
	rts
.Lreleased:
	mov.l er0, er0
	rts
.Lletter:
	cmp.l #0x04000000, er0
	beq .Lreturn
	cmp.l #0x08000000, er0
	beq .Lreturn
	cmp.l #0x20000000, er0
.Lreturn:
	rts
