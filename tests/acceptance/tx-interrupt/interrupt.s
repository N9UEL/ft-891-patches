; RadioSim fault injection only. Run before TGI0A, with the interrupt
; frame intact. Save the only scratch register; stock RTE restores CCR.
; Never start a request. Only experiment during the observer's stall.
	.h8300sx
	.text
	.global _tick
_tick:
	mov.l er0, @-er7
	mov.b @phase:24, r0l
	cmp.b #1, r0l
	bne .Lstock
	mov.b @elapsed:24, r0l
	cmp.b #75, r0l
	bhs .Lstock
	inc.b r0l
	mov.b r0l, @elapsed:24
	cmp.b #75, r0l
	bne .Lstock
	mov.b @txb_active:24, r0l
	cmp.b #3, r0l
	bne .Lstock
	; Withdraw only the mod request. Keep its power lock for teardown.
	bclr #0, @txb_active:24
	mov.l #clear_gate, er0
	beq .Lstock
	; Experimental one-shot clear. No persistent inhibit or rekey guard.
	bclr #2, @phdr:24
.Lstock:
	mov.l @er7+, er0
	jmp @stock_tick:24
