; Synthetic SWEEP tool for RadioSim only. No device I/O.
; Function-pages owns the MULTI gesture, including repeats and key-up.
	.h8300sx
	.text
	.global _sweep, _session_event
_sweep:
	cmp.b #0, r0l
	beq .Llabel:16
	cmp.b #2, r0l
	beq draw_page:16
	cmp.b #3, r0l
	beq turn:16
	cmp.b #6, r0l
	beq dismiss:16
	cmp.b #1, r0l
	bne .Lrefuse
	mov.l @lease:24, er0
	bne .Lrefuse
	mov.l #3, er0                ; fixture owner
	mov.l #44, er1
	mov.l #lease_ticks, er2      ; bounded even after completion
	jsr @acquire:24
	mov.l er0, @lease:24
	beq .Lrefuse                 ; busy: never enqueue or steal
	jsr @inspect:24
	cmp.l #2, er0
	bne .Lrefuse
	mov.b #255, r0l
	mov.b r0l, @(42,er1)         ; hidden cursor
	mov.b #1, r0l
	mov.b r0l, @(43,er1)         ; synthetic bypass
	mov.b #8, r0l
	mov.b r0l, @divider:24
	mov.w #0x5056, r0            ; PV: preview, no tap/hold actions
	rts
.Lrefuse:
	sub.w r0, r0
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

; A missing ACK sets retry until the stock sender's next frame. Leave
; retransmission to stock, but stop replay on the first observed retry
; or loss of PANEL ready. Never carry the lease into recovery.
	mov.b @panel_link:24, r0l
	and.b #0x90, r0l
	cmp.b #0x80, r0l
	bne .Llost

; Slot 2 drops the grid before this tick if it loses RX focus. Also stop
; on a competing key, but never treat the opening MULTI hold as a cancel.
	mov.b @popup:24, r0l
	and.b #0xf8, r0l
	cmp.b #0x80, r0l
	bne .Lstop
	btst #7, @wait_flags:24
	bne .Lstop
	mov.l @held_keys:24, er0
	and.l #0xfcffffff, er0       ; Function Pages handles F back/exit
	bne .Lstop
	sub.l er2, er2
	mov.b @(41,er1), r2l
	cmp.b #41, r2l
	bhs .Lreturn:16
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

.Llost:
	mov.b #1, r1l
	bra .Lfinish
.Lstop:
	sub.b r1l, r1l
.Lfinish:
	mov.l @lease:24, er0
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

; Slot zero revokes access on CANCEL. Only CLEANUP may confirm that
; lease. Ordinary dismissal releases the active lease synchronously.
dismiss:
	mov.l @lease:24, er0
	beq .Ldone
	jsr @inspect:24
	cmp.l #2, er0
	beq .Lstop:16
.Ldone:
	rts

turn:
	mov.w r0, @-er7
	mov.l @lease:24, er0
	jsr @inspect:24
	mov.w @er7+, r2
	cmp.l #2, er0
	bne .Ldone
	mov.w r2, r0
	mov.b @(41,er1), r2l
	cmp.b #41, r2l
	bne .Lstop:16
	mov.b @(42,er1), r2l
	btst #2, r0h
	bne .Lback
	cmp.b #40, r2l
	bhs .Lhandled
	inc.b r2l
	bra .Lcursor
.Lback:
	cmp.b #0, r2l
	beq .Lhandled
	dec.b r2l
.Lcursor:
	mov.b r2l, @(42,er1)
.Lhandled:
	rts

; DRAW_PAGE supplies the whole grid. On expiry or a warning, ask the
; provider to rebuild MODS in this same frame.
draw_page:
	mov.l er1, @-er7
	mov.b @overlays:24, r0l
	and.b #0x67, r0l
	bne .Lback_out
	mov.l @lease:24, er0
	beq .Lback_out
	jsr @inspect:24
	cmp.l #2, er0
	bne .Lback_out
	mov.l @er7+, er2
	mov.b #65, r0l
	sub.b r0h, r0h
.Lpad:
	mov.b r0h, @er2
	adds #1, er2
	dec.b r0l
	bne .Lpad
	mov.b #10, r0l
	mov.b r0l, @(-64,er2)
	mov.l #0x53494d31, er0       ; SIM1
	mov.l er0, @(-62,er2)
	mov.b #11, r0l
.Lsend:
	mov.l @er1+, er3
	mov.l er3, @er2
	adds #4, er2
	dec.b r0l
	bne .Lsend
	sub.w r0, r0
	rts
.Lback_out:
	mov.l @er7+, er1
	mov.w #0x424b, r0            ; BK
	rts

	.section .rodata
label:
	.byte 5
	.ascii "SWEEP"
samples:
	.byte 28,27,25,23,21,20,19,18,16,16,15,14,13,13,13,13,12,13,13,13,13
	.byte 13,14,14,14,15,16,16,17,18,19,20,20,22,23,24,25,26,28,29,30
