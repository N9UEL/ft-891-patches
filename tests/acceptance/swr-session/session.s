; Synthetic SWEEP tool for RadioSim only. No stock hooks or device I/O.
; Function-pages owns the MULTI gesture, including repeats and key-up.
	.h8300sx
	.text
	.global _sweep, _session_event
_sweep:
	cmp.b #0, r0l
	beq .Llabel
	mov.l @lease:24, er0
	bne .Lstop:16                ; another press dismisses
	mov.l #3, er0                ; fixture owner
	mov.l #44, er1
	mov.l #800, er2              ; bounded even after completion
	jsr @acquire:24
	mov.l er0, @lease:24
	beq .Lreturn                 ; busy: never enqueue or steal
	jsr @inspect:24
	cmp.l #2, er0
	bne .Lreturn
	mov.b #255, r0l
	mov.b r0l, @(42,er1)         ; hidden cursor
	mov.b #1, r0l
	mov.b r0l, @(43,er1)         ; synthetic bypass
	mov.b #8, r0l
	mov.b r0l, @divider:24
.Lreturn:
	rts

.Llabel:
	mov.l #label, er2
	mov.b #6, r0l
.Lcopy:
	mov.b @er2+, r0h
	mov.b r0h, @er1
	adds #1, er1
	dec.b r0l
	bne .Lcopy
	rts

_session_event:
	cmp.b #0, r0l
	beq .Lforget:16
	cmp.b #2, r0l                ; slot 0 revoked ACTIVE; wait for CLEANUP
	beq .Lreturn
	mov.l @lease:24, er0
	beq .Lreturn
	jsr @inspect:24
	cmp.l #3, er0
	beq .Ldiscard:16             ; global cleanup or local timeout
	cmp.l #2, er0
	bne .Lforget:16              ; stale token, never touch foreign data

; Slot 2 drops the grid before this tick if it loses RX focus. Also stop
; on a competing key, but never treat the opening MULTI hold as a cancel.
	mov.b @popup:24, r0l
	and.b #0xf8, r0l
	cmp.b #0x80, r0l
	bne .Lstop
	btst #7, @wait_flags:24
	bne .Lstop
	mov.l @held_keys:24, er0
	and.l #0xfeffffff, er0
	bne .Lstop
	sub.l er2, er2
	mov.b @(41,er1), r2l
	cmp.b #41, r2l
	bhs .Lreturn
	mov.b @divider:24, r0l
	dec.b r0l
	bne .Lsave
	mov.b @(samples:32,er2), r0l
	mov.l er1, er3
	add.l er2, er3
	mov.b r0l, @er3
	inc.b r2l
	mov.b r2l, @(41,er1)
	cmp.b #41, r2l
	bne .Lreload
	mov.b #30, r0l
	mov.b r0l, @(42,er1)
.Lreload:
	mov.b #8, r0l                ; one fixture point per eight pulses
.Lsave:
	mov.b r0l, @divider:24
	rts

.Lstop:
	mov.l @lease:24, er0
	sub.b r1l, r1l
	jsr @finish:24
	mov.l @lease:24, er0
	jsr @inspect:24
	cmp.l #3, er0
	bne .Lforget
.Ldiscard:
	; No outstanding work. Wipe only our 44 bytes before confirming.
	sub.l er0, er0
	mov.b #11, r2l
.Lwipe:
	mov.l er0, @er1
	adds #4, er1
	dec.b r2l
	bne .Lwipe
	mov.l @lease:24, er0
	jsr @confirm:24
.Lforget:
	sub.l er0, er0
	mov.l er0, @lease:24
	mov.b r0l, @divider:24
	rts

	.section .rodata
label:
	.byte 5
	.ascii "SWEEP"
samples:
	.byte 28,27,25,23,21,20,19,18,16,16,15,14,13,13,13,13,12,13,13,13,13
	.byte 13,14,14,14,15,16,16,17,18,19,20,20,22,23,24,25,26,28,29,30
