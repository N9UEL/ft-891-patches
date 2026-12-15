; In-memory RadioSim fault injection only. Observe Quick Tune, never key it.
; Slot 4: request global cancellation once on the first slow tick with the
; modeled gate high. Only count matching callbacks in order.
	.h8300sx
	.text
	.global _observe
_observe:
	mov.b @phase:24, r1l
	cmp.b #1, r0l
	beq .Ltick
	cmp.b #7, r0h
	bne .Ldone
	inc.b r1l
	cmp.b r1l, r0l
	bne .Ldone
	mov.b r0l, @phase:24
.Ldone:
	rts
.Ltick:
	cmp.b #0, r1l
	bne .Ldone
	btst #2, @phdr:24
	beq .Ldone
	mov.b #7, r0l
	jsr @cancel:24
	mov.b #1, r0l
	mov.b r0l, @phase:24
; Zero normally. The stall test delays the next foreground pass while
; TPU0 interrupts and the watchdog continue. Bound even a missing tick.
	mov.l #stall_ms, er0
	beq .Ldone
	mov.b @tick:24, r1h
	mov.l #400000, er2
.Lwait:
	mov.b @tick:24, r1l
	sub.b r1h, r1l
	cmp.b r0l, r1l
	bhs .Ldone
	dec.l #1, er2
	bne .Lwait
	rts
