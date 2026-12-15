; MODS slot 1. SELECT asks Function Pages 0.4 to close F-LIST. Only the
; synchronous RUN_RX callback can start a tune. Older providers ignore RX.
	.h8300sx
	.text
	.global _qt_tool
	.equ RUN_RX, 7

_qt_tool:
	cmp.b #0, r0l
	bne .Lselect
	mov.l #label, er2
	mov.b #6, r0l
.Llabel:
	mov.b @er2+, r0h
	mov.b r0h, @er1
	adds #1, er1
	dec.b r0l
	bne .Llabel
	rts
.Lselect:
	cmp.b #1, r0l
	bne .Lrun
	mov.w #0x5258, r0            ; RX
	rts
.Lrun:
	cmp.b #RUN_RX, r0l
	bne .Lno:16
	jsr @qt_ensure_init:24
	mov.b @qt_active:24, r0l
	bne .Lno:16                 ; includes power lock during teardown
	mov.l @held_keys:24, er0
	cmp.l #0x01000000, er0       ; MULTI alone
	bne .Lno:16
	mov.b @panel_link:24, r0l
	and.b #0x90, r0l
	cmp.b #0x80, r0l
	bne .Lno:16
	btst #3, @panel_test_mode_flags:24
	bne .Lno:16
	btst #7, @panel_tx_trigger_flags:24
	bne .Lno:16
	btst #2, @io_phdr:24
	bne .Lno:16
	mov.b @swr_display_flags:24, r0l
	and.b #0x50, r0l
	bne .Lno:16
	; Require idle RX sequencer state (0) and normal operating screen.
	mov.b	@tx_rx_seq_state:24, r0l
	cmp.b	#0, r0l
	bne	.Lno:16

	mov.b	@panel_special_mode_flags:24, r0l
	and.b	#0x82, r0l
	bne	.Lno:16

	mov.b	@radio_mode_flags:24, r0l
	and.b	#0x89, r0l
	bne	.Lno:16

	mov.b	@cw_edit_and_list_flags:24, r0l
	and.b	#0x80, r0l
	bne	.Lno:16

	mov.b	@panel_list_screen_flags:24, r0l
	and.b	#0x90, r0l
	bne	.Lno:16

	mov.b	@panel_popup_screen_flags:24, r0l
	and.b	#0xf8, r0l
	bne	.Lno:16

	mov.b	@wait_display_flags:24, r0l
	and.b	#0x80, r0l
	bne	.Lno:16

	mov.b	@atas_active_and_tx_flags:24, r0l
	and.b	#0x70, r0l
	bne	.Lno:16

	mov.b	@wait_tuner_flags:24, r0l
	and.b	#0x80, r0l
	bne	.Lno:16

	mov.b	@scan_status_flags:24, r0l
	and.b	#0x80, r0l
	bne	.Lno:16

	mov.b	@quick_dial_rounding_flags:24, r0l
	and.b	#0x80, r0l
	bne	.Lno:16

	mov.b	@vfo_temp_and_tx_flags:24, r0l
	and.b	#0x41, r0l
	bne	.Lno:16

	mov.b	@mox_flags:24, r0l
	and.b	#0xf8, r0l
	bne	.Lno:16

	mov.b	@cw_spot_flags:24, r0l
	and.b	#0x02, r0l
	bne	.Lno:16

	mov.b	@cat_control_flags:24, r0l
	and.b	#0x80, r0l
	bne	.Lno:16

	; Enforce stock TX band limits before starting carrier.
	jsr	@tx_band_check_update:24
	bcc	.Loob:8
	jsr	@vfo_load_rx:24		; band check selects TX in SPLIT

	; Snapshot main VFO dial encoder, arm 10.00 s timer, and activate.
	mov.b	@panel_enc1_raw:24, r0l
	mov.b	r0l, @qt_enc1_snap:24
	mov.w	#1000, r0
	mov.w	r0, @qt_ticks:24
	mov.b	#3, r0l			; carrier request + power lock
	mov.b	r0l, @qt_active:24
	mov.b	#1, r0l
	rts

.Loob:
	jsr	@vfo_load_rx:24
	jsr	@beep_error_tone:24
	mov.b	#1, r0l
	rts

.Lno:
	sub.w r0, r0
	rts

	.section .rodata
label: .byte 5
	.ascii "QTUNE"
