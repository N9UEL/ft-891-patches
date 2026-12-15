; Synthetic SWEEP tool for RadioSim only. No device I/O.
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
	mov.l #lease_ticks, er2      ; bounded even after completion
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
	and.l #0xfeffffff, er0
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

	.global _session_turn, _session_compare
; Called before the grid's turn handler in this test image only. A turn
; during progress or while holding a key cancels instead of moving the VFO.
_session_turn:
	mov.w r0, @-er7
	mov.l @lease:24, er0
	beq .Lpass
	jsr @inspect:24
	cmp.l #2, er0
	bne .Lpass
	mov.w @er7+, r0
	mov.l @held_keys:24, er2
	bne .Labort
	mov.b @(41,er1), r2l
	cmp.b #41, r2l
	bne .Labort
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
	mov.b #1, r0l
	rts
.Labort:
	bsr .Lstop:16
	bra .Lhandled
.Lpass:
	mov.w @er7+, r0
	sub.b r0l, r0l
	rts

; The grid builder has finished. Keep the common block and let the stock
; comparison and SCI5 sender handle changes, framing and checksums.
_session_compare:
	stm.l er0-er3, @-er7
	mov.l @lease:24, er0
	beq .Lcompare
	mov.l @grid+3:24, er0        ; MODS header, not another function page
	cmp.l #0x4d4f4453, er0
	bne .Lwithdraw
	mov.b @overlays:24, r0l
	and.b #0x67, r0l             ; ignore placement/width bits
	bne .Lwithdraw
	mov.l @lease:24, er0
	jsr @inspect:24
	cmp.l #2, er0
	bne .Lcompare
	mov.b #10, r0l               ; layout 10 uses only the first three cells
	mov.b r0l, @grid+1:24
	mov.l #0x53494d31, er0       ; SIM1
	mov.l er0, @grid+3:24
	mov.l #grid+65, er2          ; last 44 bytes of the 109-byte grid
	mov.b #11, r0l
.Lsend:
	mov.l @er1+, er3
	mov.l er3, @er2
	adds #4, er2
	dec.b r0l
	bne .Lsend
	bra .Lcompare
.Lwithdraw:
	bsr .Lstop:16
.Lcompare:
	ldm.l @er7+, er0-er3
	jmp @compare:24

	.section .rodata
label:
	.byte 5
	.ascii "SWEEP"
samples:
	.byte 28,27,25,23,21,20,19,18,16,16,15,14,13,13,13,13,12,13,13,13,13
	.byte 13,14,14,14,15,16,16,17,18,19,20,20,22,23,24,25,26,28,29,30
