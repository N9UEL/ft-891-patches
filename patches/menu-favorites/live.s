; MAIN 01-10: live RX Menu favorites. Private focus, not a fake F-LIST ID.
; The stock menu stepper uses the encoder's direction and magnitude. It
; selects the saved slot by menu index, not by the current band or mode.
	.h8300sx
	.section .text
	.align 2
	.global _fav_recall_menu
	.global _fav_live_turn
	.global _fav_live_tick
	.global _fav_live_key
	.global _fav_live_frame

; Optional caller ABI (FPW1): r0l = validated menu index, clobbers er0-er3.
; Call only for a recognized RX gesture. Caller owns key suppression/beep.
_fav_recall_menu:
	jsr	@live_supported:24
	beq	.Lopen:8
	; All other entries are browse-only, including reset and versions.
	mov.b	r0l, @menu_selected_index:24
	sub.b	r0l, r0l
	mov.b	r0l, @menu_cursor_row:24
	mov.b	@radio_mode_flags:24, r0l
	and.b	#0xfb, r0l
	or.b	#0x08, r0l
	mov.b	r0l, @radio_mode_flags:24
	rts
.Lopen:
	mov.b	r0l, r1l
	jsr	@live_rx:24
	beq	.Ldeny:8
	; Don't replay movement sampled before the shortcut.
	mov.b	@panel_enc2_raw:24, r0l
	mov.b	r0l, @multi_knob_prev_raw:24
	mov.b	#0x50, r1h
	mov.w	r1, @live_focus:24
.Lrefresh:
	mov.w	#300, r0		; ~3 seconds, renewed on a turn
	mov.w	r0, @live_ticks:24
.Ldeny:
	rts

; Return zero (Z set) off the normal RX screen. Recheck before each edit,
; not just at recall, and drop ownership at the start of a TX transition.
live_rx:
	mov.b	@wait_display_flags:24, r0l
	btst	#7, r0l
	bne	.Lunsafe:16
	mov.b	@tx_rx_seq_state:24, r0l
	bne	.Lunsafe:16
	mov.b	@mox_flags:24, r0l
	and.b	#0xf8, r0l
	bne	.Lunsafe:8
	mov.b	@cw_spot_flags:24, r0l
	btst	#1, r0l
	bne	.Lunsafe:8
	mov.b	@cat_control_flags:24, r0l
	btst	#7, r0l
	bne	.Lunsafe:8
	mov.b	@io_phdr:24, r0l
	btst	#2, r0l
	bne	.Lunsafe:8
	mov.b	@radio_mode_flags:24, r0l
	and.b	#0x8f, r0l		; never adopt a pending Menu edit
	bne	.Lunsafe:8
	mov.b	@panel_popup_screen_flags:24, r0l
	and.b	#0xf8, r0l
	bne	.Lunsafe:8
	mov.b	@panel_list_screen_flags:24, r0l
	and.b	#0x90, r0l
	bne	.Lunsafe:8
	mov.b	@panel_special_mode_flags:24, r0l
	and.b	#0x82, r0l
	bne	.Lunsafe:8
	mov.b	@cw_edit_and_list_flags:24, r0l
	btst	#7, r0l
	bne	.Lunsafe:8
	mov.b	@tuner_active_flags:24, r0l
	btst	#1, r0l
	bne	.Lunsafe:8
	mov.b	@vfo_temp_and_tx_flags:24, r0l
	btst	#6, r0l
	bne	.Lunsafe:8
	mov.b	#1, r0l
	rts
.Lunsafe:
	sub.b	r0l, r0l
	rts

; Return Z set for a vetted Menu index. Keep the same allowlist for both
; opening and using the focus; never dispatch an arbitrary scratch byte.
live_supported:
	cmp.b	#0x0c, r0l		; 04-01 KEYER TYPE
	beq	.Lresult:8
	cmp.b	#0x62, r0l		; 11-07 SSB BFO (global)
	beq	.Lresult:8
	cmp.b	#0x84, r0l		; 16-01 through 16-06 only
	blo	.Lresult:8		; out of range: Z already clear
	cmp.b	#0x89, r0l
	bhi	.Lresult:8
	cmp.b	r0l, r0l		; in range: set Z, preserve index
.Lresult:
	rts

; Z clear only for an exact live tag and a running timer.
live_active:
	mov.w	@live_focus:24, r0
	cmp.b	#0x50, r0h
	bne	.Lunsafe:8
	jsr	@live_supported:24
	bne	.Lunsafe:8
	mov.w	@live_ticks:24, r0
	rts
live_close:
	sub.l	er0, er0
	mov.l	er0, @live_focus:24
	rts

; Wrap the slow tick without borrowing or rearming the stock focus timer.
_fav_live_tick:
	mov.l	er0, @-er7
	jsr	@live_active:24
	beq	.Ltick_done:8
	jsr	@live_rx:24
	beq	.Lexpire:8
	mov.w	@live_ticks:24, r0
	dec.w	#1, r0
	beq	.Lexpire:8
	mov.w	r0, @live_ticks:24
	bra	.Ltick_done:8
.Lexpire:
	jsr	@live_close:24
.Ltick_done:
	mov.l	@er7+, er0
	jmp	@softkey_focus_timer_tick:24

; modal_key[2]: the original chord's release is not a new press. A fresh
; MULTI push or F tap dismisses; other keys cancel then dispatch normally.
_fav_live_key:
	cmp.b	#0, r0h
	bne	.Lpass:8
	mov.b	r0l, r1l
	jsr	@live_active:24
	beq	.Lpass:8
	jsr	@live_close:24
	cmp.b	#1, r1l
	bhi	.Lpass:8
	bset	#0, @key_event_flags:24
	mov.b	#1, r0l
	rts
.Lpass:
	sub.b	r0l, r0l
	rts

; Intercept the shared route before the idle-multi hook at 0x00b98c.
; The original dispatch tail clears the step count on both paths.
_fav_live_turn:
	stm.l	er0-er3, @-er7
	jsr	@live_active:24
	beq	.Lstock:8
	jsr	@live_rx:24
	beq	.Lcancel:8
	stm.l	er4-er6, @-er7
	mov.b	@menu_selected_index:24, r0l
	mov.w	r0, @-er7
	mov.b	@live_focus+1:24, r0l
	mov.b	r0l, @menu_selected_index:24
	jsr	@menu_edit_step:24
	; The saved settings block includes the numbered Menu cursor.
	mov.w	@er7+, r0
	mov.b	r0l, @menu_selected_index:24
	jsr	@menu_save_if_dirty:24
	bclr	#1, @radio_mode_flags:24
	ldm.l	@er7+, er4-er6
	jsr	@.Lrefresh:24
	bra	.Lconsumed:8
.Lcancel:
	jsr	@live_close:24
.Lconsumed:
	ldm.l	@er7+, er0-er3
	jmp	@multi_knob_finish:24
.Lstock:
	ldm.l	@er7+, er0-er3
	jsr	@multi_knob_clear_temp_toast:24
	jmp	@multi_knob_route_continue:24

; At the final 0x20 comparison the stock labels, page badge, voltmeter and
; idle-multi overlay are complete. Change only the center box and its flag.
_fav_live_frame:
	stm.l	er0-er3, @-er7
	jsr	@live_active:24
	beq	.Lframe_done:16
	jsr	@live_rx:24
	beq	.Lframe_done:16
	stm.l	er4-er6, @-er7
	; Stock formats a 15-byte value. Stage it in the first half of the
	; 28-byte box so it can't run into the next field.
	mov.l	#live_box, er3
	mov.b	#28, r1l
	mov.b	#0x20, r0l
.Lblank:
	mov.b	r0l, @er3+
	dec.b	r1l
	bne	.Lblank:8
	mov.l	#live_box, er3
	mov.b	@live_focus+1:24, r0l
	jsr	@menu_item_format_value:24
	ldm.l	@er7+, er4-er6
	mov.l	#live_box, er2
	mov.l	#live_box+14, er3
	mov.b	@live_focus+1:24, r0l
	cmp.b	#0x84, r0l
	bhs	.Lwatts:8
	; Both stock choice tables fit (longest option: eight characters).
	; Copy just the visible field before overwriting row one with the title.
	mov.b	#14, r1l
.Lchoice:
	mov.b	@er2+, r0l
	mov.b	r0l, @er3+
	dec.b	r1l
	bne	.Lchoice:8
	bra	.Lname:8
.Lwatts:
	mov.b	#3, r1l			; 1..3 decimal digits
.Ldigits:
	mov.b	@er2+, r0l
	cmp.b	#0x30, r0l
	blo	.Lunit:8
	cmp.b	#0x39, r0l
	bhi	.Lunit:8
	mov.b	r0l, @er3+
	dec.b	r1l
	bne	.Ldigits:8
.Lunit:
	mov.b	#0x57, r0l		; W
	mov.b	r0l, @er3
.Lname:
	mov.b	@live_focus+1:24, r0l
	mov.b	#35, r0h
	mulxu.b	r0h, r0
	extu.l	er0
	add.l	#menu_labels+15, er0
	mov.l	#live_box, er2
	mov.b	#14, r1l
.Ltitle:
	mov.b	@er0+, r1h
	mov.b	r1h, @er2+
	dec.b	r1l
	bne	.Ltitle:8
	bset	#0, @status_overlay_flags:24
.Lframe_done:
	ldm.l	@er7+, er0-er3
	jmp	@memcmp_and_copy_short:24
