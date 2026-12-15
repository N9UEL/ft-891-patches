; MAIN 01-10. Cooperative foreground API, never called from interrupts.
; The four full-width jumps are the fixed ABI 1 table. Clobber ER0..3, CCR.
	.h8300sx
	.text
	.global _sb_acquire
	.global _sb_inspect
	.global _sb_finish
	.global _sb_confirm
	.global _sb_lifecycle
	.equ FREE, 1
	.equ ACTIVE, 2
	.equ CLEANUP, 3
_sb_acquire:
	jmp @.Lacquire:24
_sb_inspect:
	jmp @.Linspect:24
_sb_finish:
	jmp @.Lfinish:24
_sb_confirm:
	jmp @.Lconfirm:24

; INIT is the only transition from reset (zero) to FREE. No unowned
; or initializing access. Timeout only requests cleanup; never steal.
_sb_lifecycle:
	cmp.b #0, r0l
	bne .Levent
	sub.l er0, er0
	mov.l er0, @sb_token:24
	mov.l er0, @sb_ticks:24
	bra .Lfree:16
.Levent:
	mov.b @sb_phase:24, r1l
	cmp.b #ACTIVE, r1l
	bne .Lret
	cmp.b #2, r0l
	beq .Lcancel
	cmp.b #1, r0l
	bne .Lret
	mov.w @sb_ticks:24, r1
	dec.w #1, r1
	mov.w r1, @sb_ticks:24
	bne .Lret
	mov.b #255, r0h
.Lcancel:
	mov.b r0h, r1l
	bra .Lclosing:16
.Lret:
	rts

; ER0 owner 1..254, ER1 size 1..96, ER2 lease 1..65535 slow pulses.
; On success ER0 = (generation << 8) | owner. No wrap within a boot.
.Lacquire:
	mov.b @sb_phase:24, r3l
	cmp.b #FREE, r3l
	bne .Ldeny
	cmp.l #1, er0
	blo .Ldeny
	cmp.l #254, er0
	bhi .Ldeny
	cmp.l #1, er1
	blo .Ldeny
	cmp.l #96, er1
	bhi .Ldeny
	cmp.l #1, er2
	blo .Ldeny
	cmp.l #65535, er2
	bhi .Ldeny
	mov.l @sb_token:24, er3
	add.l #256, er3
	bcs .Ldeny
	mov.b r0l, r3l
	mov.l er3, @sb_token:24
	mov.w r2, @sb_ticks:24
	sub.l er0, er0
	mov.b r0l, @sb_reason:24
	mov.l #sb_data, er1
	mov.b #24, r2l
.Lwipe:
	mov.l er0, @er1
	adds #4, er1
	dec.b r2l
	bne .Lwipe
	mov.b #ACTIVE, r0l
	mov.b r0l, @sb_phase:24
	mov.l er3, er0
	rts
.Ldeny:
	sub.l er0, er0
	sub.l er1, er1
	sub.l er2, er2
	rts

; Inspect ER0 token on every access. CLEANUP permits teardown only.
; Return ER0 phase, ER1 payload address, ER2 reason; all zero on failure.
.Linspect:
	mov.l @sb_token:24, er3
	cmp.l er3, er0
	bne .Ldeny
	sub.l er0, er0
	mov.b @sb_phase:24, r0l
	cmp.b #ACTIVE, r0l
	beq .Laccess
	cmp.b #CLEANUP, r0l
	bne .Ldeny
.Laccess:
	mov.l #sb_data, er1
	sub.l er2, er2
	mov.b @sb_reason:24, r2l
	rts

; Finish ER0 token with R1L reason (zero = normal). First reason wins.
.Lfinish:
	mov.l @sb_token:24, er3
	cmp.l er3, er0
	bne .Ldeny
	mov.b @sb_phase:24, r2l
	cmp.b #ACTIVE, r2l
	bne .Ldeny
.Lclosing:
	mov.b r1l, @sb_reason:24
	mov.b #CLEANUP, r0l
	mov.b r0l, @sb_phase:24
	bra .Lok

; Confirm ER0 token only after cleanup. Keep generation for next caller.
.Lconfirm:
	mov.l @sb_token:24, er3
	cmp.l er3, er0
	bne .Ldeny:16
	mov.b @sb_phase:24, r2l
	cmp.b #CLEANUP, r2l
	bne .Ldeny:16
.Lfree:
	mov.b #FREE, r0l
	mov.b r0l, @sb_phase:24
.Lok:
	mov.l #1, er0
	rts
