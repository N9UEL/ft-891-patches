; Page-local numbered keys. Keep stock function IDs in both the live slots
; and the original page banks. Only these independent overrides name Menus or MODS.
	.h8300sx
	.section .text
	.align 2
	.global _skp_load_menus
	.global record, write_record, rx_common, slot_record, decode_record
	.global _skp_labels
	.global _skp_menu_frame
	.global _skp_tick
	.global _skp_key
	.global _skp_save_a, _skp_save_b, _skp_save_c

	.global _skp_f_preview
; ---------------------------------------------------------------------------
; key-bus f_preview[1] ([F] held >= 250 ms): _skp_f_preview
;   Input: er2 = operating payload base (0xff2494).
;   Writes inverted "PG2" (when on Page 0) or "PG1" (when on Page 1) into
;   op_softkey_3 (@(118, er2), above [CLAR]).
; ---------------------------------------------------------------------------
_skp_f_preview:
	mov.l	er2, @-er7
	jsr	@skp_ensure_loaded:24
	mov.l	@er7+, er2

	mov.b	#1, r0l
	mov.b	r0l, @skp_shift:24
	mov.l	#0x83504732, er0	; inverted PG2, or PG1 from page 2
	mov.b	@skp_ram_buf+1:24, r1l
	sub.b	r1l, r0l
	mov.l	er0, @(118:16, er2)
	mov.w	#0x2020, r0
	mov.w	r0, @(122:16, er2)
	rts

_skp_load_menus:
	sub.l	er0, er0
	mov.l	er0, @skp_prompt:24
	mov.w	r0, @skp_press:24
	mov.b	r0l, @skp_hint:24
	mov.w	#0x5b80, r1
	mov.w	#24, r2
	mov.l	#skp_records, er3
	jmp	@fram_read_block:24

; r0l = local slot 0..2 -> r0h = absolute slot 0..5, er3 = its record.
record:
	mov.b	@skp_ram_buf+1:24, r0h
	beq	.Lfirst:8
	add.b	#3, r0l
.Lfirst:
slot_record:
	extu.w	r0
	extu.l	er0
	mov.l	er0, er3
	shll.l	#2, er3
	add.l	#skp_records, er3
	mov.b	r0l, r0h
	rts

; Return Menu index, MODS code (0xa0..0xfe), 0x9f for damaged MODS
; records (stay inert), or 0xff for absent/invalid legacy Menu records.
lookup:
	jsr	@record:24
decode_record:
	mov.b	@er3, r0l
	cmp.b	#0x4d, r0l
	beq	.Lmods:8
	cmp.b	#0x4b, r0l
	bne	.Labsent:8
	mov.b	@(1:16, er3), r0l
	cmp.b	r0h, r0l
	bne	.Labsent:8
	mov.b	@(3:16, er3), r0l
	not.b	r0l
	cmp.b	#0x9e, r0l
	bhi	.Labsent:8
	mov.b	@(2:16, er3), r0h
	cmp.b	r0h, r0l
	bne	.Labsent:8
	rts
.Lmods:
	mov.b	@(1,er3), r0l
	cmp.b	r0h, r0l
	bne	.Ldamaged
	mov.b	@(2,er3), r0l
	cmp.b	#0xa0, r0l
	blo	.Ldamaged
	cmp.b	#0xff, r0l
	beq	.Ldamaged
	mov.b	@(3,er3), r0h
	not.b	r0h
	cmp.b	r0h, r0l
	bne	.Ldamaged
	rts
.Ldamaged:
	mov.b	#0x9f, r0l
	rts
.Labsent:
	mov.b	#0xff, r0l
	rts

; er3 points into skp_records. Write only the selected record.
write_record:
	mov.l	er3, er1
	sub.l	#skp_records, er1
	add.w	#0x5b80, r1
	mov.w	#4, r2
	jmp	@fram_write_block:24

; Success-only F-LIST paths, including assigning the underlying ID again.
; A failed/aborted hold never reaches one of these saves.
_skp_save_a:
	stm.l	er0-er3, @-er7
	mov.b	#0, r0l
	bra	.Lsave_ab:8
_skp_save_b:
	stm.l	er0-er3, @-er7
	mov.b	#1, r0l
.Lsave_ab:
	jsr	@clear_record:24
	ldm.l	@er7+, er0-er3
	jmp	@fram_save_setting_16e:24
_skp_save_c:
	stm.l	er0-er3, @-er7
	mov.b	#2, r0l
	jsr	@clear_record:24
	ldm.l	@er7+, er0-er3
	jmp	@fram_save_setting_170:24
clear_record:
	mov.w	r0, @-er7
	jsr	@skp_ensure_loaded:24
	mov.w	@er7+, r0
	jsr	@lookup:24
	cmp.b	#0xff, r0l
	beq	.Lno_clear:8
	mov.l	#0xffffffff, er0
	mov.l	er0, @er3
	jmp	@write_record:24
.Lno_clear:
	rts

; Patch only ABC labels in the completed operating frame. The Shift
; renderer runs earlier, so let its inverted shared favorites win.
_skp_labels:
	stm.l	er0-er3, @-er7
	stm.l	er4-er6, @-er7
	jsr	@skp_ensure_loaded:24
	mov.b	@skp_shift:24, r0l
	beq	.Lplain:8
	mov.l	@fav_preview_ptr:24, er0
	cmp.l	#0xffffffff, er0
	bne	.Llabels_done:16
.Lplain:
	mov.l	#panel_operating_frame+101, er2
	sub.b	r1l, r1l
.Llabel:
	mov.b	r1l, r0l
	jsr	@lookup:24
	cmp.b	#0xff, r0l
	beq	.Lnext:8
	cmp.b	#0x9f, r0l
	blo	.Lmenu_label
	stm.l	er1-er2, @-er7
	jsr	@mods_label:24
	ldm.l	@er7+, er1-er2
	bra	.Lnext
.Lmenu_label:
	mov.b	#3, r0h
	mulxu.b	r0h, r0
	extu.l	er0
	add.l	#fav_menu_abbr_table, er0
	mov.b	#3, r1h
	mov.b	r1h, @er2
	mov.b	@er0+, r1h
	mov.b	r1h, @(1:16, er2)
	mov.b	@er0+, r1h
	mov.b	r1h, @(2:16, er2)
	mov.b	@er0, r1h
	mov.b	r1h, @(3:16, er2)
	mov.w	#0x2020, r0
	mov.w	r0, @(4:16, er2)
.Lnext:
	add.l	#6, er2
	inc.b	r1l
	cmp.b	#3, r1l
	blo	.Llabel:8
.Llabels_done:
	ldm.l	@er7+, er4-er6
	ldm.l	@er7+, er0-er3
	; Resume after the six-byte frame pointer load, before comparison.
	mov.l	#panel_operating_frame, er1
	jmp	@panel_operating_continue:24

; Z clear only on RX, outside special and secondary screens. The caller
; distinguishes numbered browse from operating, edit and F-LIST.
rx_ok:
	mov.b	@panel_popup_screen_flags:24, r0l
	and.b	#0xf0, r0l
	bne	.Lblocked:16
rx_common:
	mov.b	@wait_display_flags:24, r0l
	btst	#7, r0l
	bne	.Lblocked:16
	mov.b	@tx_rx_seq_state:24, r0l
	bne	.Lblocked:16
	mov.b	@mox_flags:24, r0l
	and.b	#0xf8, r0l
	bne	.Lblocked:16
	mov.b	@cw_spot_flags:24, r0l
	btst	#1, r0l
	bne	.Lblocked:8
	mov.b	@cat_control_flags:24, r0l
	btst	#7, r0l
	bne	.Lblocked:8
	mov.b	@io_phdr:24, r0l
	btst	#2, r0l
	bne	.Lblocked:8
	mov.b	@tuner_active_flags:24, r0l
	btst	#1, r0l
	bne	.Lblocked:8
	mov.b	@panel_special_mode_flags:24, r0l
	and.b	#0x82, r0l
	bne	.Lblocked:8
	mov.b	@panel_test_mode_flags:24, r0l
	btst	#3, r0l
	bne	.Lblocked:8
	mov.b	@panel_tx_trigger_flags:24, r0l
	btst	#7, r0l
	bne	.Lblocked:8
	mov.b	@vfo_temp_and_tx_flags:24, r0l
	btst	#6, r0l
	bne	.Lblocked:8
	mov.b	@cw_edit_and_list_flags:24, r0l
	btst	#7, r0l
	bne	.Lblocked:8
	mov.b	@panel_list_screen_flags:24, r0l
	and.b	#0x90, r0l
	bne	.Lblocked:8
	mov.b	#1, r0l
	rts
.Lblocked:
	sub.b	r0l, r0l
	rts

; Modal slot 3: r0h = key-bus phase, r0l = key code. A short Menu tap
; previews a destination, not a bind. Long holds still belong to Shift.
_skp_key:
	stm.l	er4-er6, @-er7
	mov.w	r0, r4
	jsr	@handle_key:24
	ldm.l	@er7+, er4-er6
	rts
handle_key:
	cmp.b	#0, r4h
	bne	.Ldecode:8
	sub.b	r0l, r0l
	mov.b	r0l, @skp_press:24
.Ldecode:
	mov.b	r4l, r5l
	cmp.b	#5, r5l
	bne	.Lab:8
	dec.b	r5l
	bra	.Labc:8
.Lab:
	cmp.b	#2, r5l
	blo	.Lcancel_pass:16
	cmp.b	#3, r5l
	bhi	.Lcancel_pass:16
.Labc:
	add.b	#-2, r5l
	jsr	@skp_ensure_loaded:24
	mov.b	@radio_mode_flags:24, r0l
	and.b	#0x8d, r0l
	cmp.b	#8, r0l
	beq	.Lbrowse:16
	cmp.b	#0, r0l
	bne	.Lcancel_pass:16
	mov.b	@panel_popup_screen_flags:24, r0l
	and.b	#0xf0, r0l
	bne	.Lcancel_pass:16
	mov.b	r5l, r0l
	jsr	@lookup:24
	cmp.b	#0xff, r0l
	beq	.Lpass:16
	mov.b	r0l, r6l
	; Even on TX never dispatch the hidden stock key (including release).
	cmp.b	#0, r4h
	bne	.Lconsume:16
	jsr	@rx_ok:24
	beq	.Lconsume:16
	cmp.b	#0x9f, r6l
	blo	.Lrecall_menu
	bset	#0, @key_event_flags:24 ; own this press even across a screen change
	jsr	@mods_press:24
	bra	.Lconsume:16
.Lrecall_menu:
	jsr	@panel_popup_aux_close:24
	mov.l	@fav_api_marker:24, er0
	cmp.l	#0x46505731, er0	; FPW1, menu-favorites >= 0.3
	bne	.Lhighlight:8
	mov.b	r6l, r0l
	jsr	@fav_api_recall:24
	bra	.Lconfirm:16
.Lhighlight:
	mov.b	r6l, @menu_selected_index:24
	sub.b	r0l, r0l
	mov.b	r0l, @menu_cursor_row:24
	bset	#3, @radio_mode_flags:24
	bra	.Lconfirm:16

.Lbrowse:
	jsr	@rx_ok:24
	beq	.Lcancel:16
	mov.b	@menu_selected_index:24, r6l
	cmp.b	#0x9e, r6l
	bhi	.Lcancel:16
	cmp.b	#0, r4h
	bne	.Lrelease:8
	mov.b	r4l, @skp_press:24
	mov.b	#1, r0l		; don't suppress the long-hold timer
	rts
.Lrelease:
	mov.b	@skp_press:24, r0l
	cmp.b	r4l, r0l
	bne	.Lcancel:16
	sub.b	r0l, r0l
	mov.b	r0l, @skp_press:24
	cmp.b	#1, r4h
	beq	.Lshort:8
	cmp.b	#2, r4h
	bne	.Lcancel:16
	mov.l	@key_hold_a_ptr:24, er0
	cmp.l	#0xffffffff, er0
	beq	.Lcancel:16
	bra	.Lcancel_pass:16	; long hold: original Shift handler
.Lshort:
	mov.b	r5l, r0l
	jsr	@record:24
	mov.b	r6l, r0l
	mov.w	@skp_prompt:24, r1
	cmp.w	r1, r0
	bne	.Lask:8
	mov.b	@skp_ticks:24, r1l
	beq	.Lask:8
	cmp.b	#225, r1l		; no blind rapid double tap
	bhi	.Lask:8
	mov.b	@skp_shown:24, r1l
	cmp.b	#1, r1l
	bne	.Lask:8
	mov.b	#0x4b, r1h
	mov.b	r0h, r1l
	mov.w	r1, @er3
	mov.b	r6l, r1h
	mov.b	r6l, r1l
	not.b	r1l
	mov.w	r1, @(2:16, er3)
	jsr	@write_record:24
	mov.b	#2, r0l		; show saved, not another confirmation
	mov.b	r0l, @skp_shown:24
	mov.b	#100, r0l
	mov.b	r0l, @skp_ticks:24
.Lconfirm:
	jsr	@beep_long_hold_confirm:24
	bra	.Lconsume:8
.Lask:
	mov.w	r0, @skp_prompt:24
	sub.b	r0l, r0l
	mov.b	r0l, @skp_shown:24
	mov.b	#1, r0l
	mov.b	r0l, @skp_hint:24	; no introductory hint after an explicit tap
	mov.b	#250, r0l
	mov.b	r0l, @skp_ticks:24
	bra	.Lconsume:8
.Lcancel_pass:
	sub.b	r0l, r0l
	mov.b	r0l, @skp_ticks:24
.Lpass:
	sub.b	r0l, r0l
	rts
.Lcancel:
	sub.b	r0l, r0l
	mov.b	r0l, @skp_ticks:24
.Lconsume:
	bset	#0, @key_event_flags:24
	mov.b	#1, r0l
	rts

; Do not leave a confirmation armed across a row change, edit, TX or exit.
prompt_valid:
	mov.b	@skp_ticks:24, r0l
	beq	.Linvalid:8
	mov.b	@radio_mode_flags:24, r0l
	and.b	#0x8d, r0l
	cmp.b	#8, r0l
	bne	.Linvalid:8
	mov.b	@menu_selected_index:24, r0l
	mov.b	@skp_prompt+1:24, r1l
	cmp.b	r0l, r1l
	bne	.Linvalid:8
	jmp	@rx_ok:24
.Linvalid:
	sub.b	r0l, r0l
	rts
_skp_tick:
	stm.l	er0-er1, @-er7
	; One brief hint per Menu visit. Leave the group visible at first,
	; then show the page and gesture for a second. Never touch edit mode.
	mov.b	@radio_mode_flags:24, r0l
	btst	#3, r0l
	bne	.Lmenu:8
	sub.b	r0l, r0l
	bra	.Lhint_store:8
.Lmenu:
	mov.b	@skp_hint:24, r0l
	bne	.Lcount:8
	mov.b	#220, r0l
.Lcount:
	cmp.b	#1, r0l
	beq	.Lhint_store:8
	dec.b	r0l
.Lhint_store:
	mov.b	r0l, @skp_hint:24
	jsr	@prompt_valid:24
	beq	.Lexpired:8
	mov.b	@skp_ticks:24, r0l
	dec.b	r0l
.Lexpired:
	mov.b	r0l, @skp_ticks:24
	ldm.l	@er7+, er0-er1
	jmp	@panel_popup_aux_timer_noop:24

; Replace only the selected row's 10-byte group field in the Menu header.
; Stock keeps drawing the item number, full title, highlight and live value.
_skp_menu_frame:
	jsr	@panel_build_menu_screen:24
	stm.l	er0-er3, @-er7
	jsr	@prompt_valid:24
	bne	.Lrow:8
	mov.b	@skp_hint:24, r0l
	cmp.b	#1, r0l
	bls	.Lframe_end:16
	cmp.b	#110, r0l
	bhi	.Lframe_end:16
	mov.b	@radio_mode_flags:24, r0l
	and.b	#0x8d, r0l
	cmp.b	#8, r0l
	bne	.Lframe_end:16
	jsr	@rx_ok:24
	beq	.Lframe_end:16
	mov.b	@skp_ram_buf+1:24, r1l
	add.b	#0x31, r1l
	mov.b	#0x50, r1h
	jsr	@group_address:24
	beq	.Lframe_end:16
	mov.w	r1, @er0		; "P1 TAP ABC" or "P2 TAP ABC"
	mov.l	#0x20544150, er1
	mov.l	er1, @(2:16, er0)
	mov.l	#0x20414243, er1
	mov.l	er1, @(6:16, er0)
	bra	.Lframe_end:16
.Lrow:
	jsr	@group_address:24
	beq	.Lframe_end:16
	bra	.Lprompt:8

group_address:
	mov.b	@menu_cursor_row:24, r0l
	cmp.b	#3, r0l
	bhi	.Linvalid_row:8
	mov.b	#50, r0h
	mulxu.b	r0h, r0
	extu.l	er0
	add.l	#menu_list_group, er0
	rts
.Linvalid_row:
	sub.l	er0, er0
	rts
.Lprompt:
	mov.b	@skp_prompt:24, r1l
	mov.b	#0x31, r1h
	cmp.b	#3, r1l
	blo	.Lpage1:8
	add.b	#-3, r1l
	inc.b	r1h
.Lpage1:
	add.b	#0x41, r1l
	mov.b	#0x50, r2l
	mov.b	r2l, @er0+
	mov.b	r1h, @er0+
	mov.b	#0x20, r2l
	mov.b	r2l, @er0+
	mov.b	r1l, @er0+
	mov.b	@skp_shown:24, r2l
	cmp.b	#2, r2l
	beq	.Lsaved:8
	mov.w	#0x3f20, r2		; "? A=OK"
	mov.b	r2h, @er0+
	mov.b	r2l, @er0+
	mov.b	r1l, @er0+
	mov.b	#0x3d, r2l
	mov.b	r2l, @er0+
	mov.w	#0x4f4b, r2
	mov.b	r2h, @er0+
	mov.b	r2l, @er0+
	mov.b	#1, r0l
	mov.b	r0l, @skp_shown:24
	bra	.Lframe_end:8
.Lsaved:
	mov.l	#0x20534156, er1		; " SAVED"
	mov.l	er1, @er0
	mov.w	#0x4544, r1
	mov.w	r1, @(4:16, er0)
.Lframe_end:
	ldm.l	@er7+, er0-er3
	rts
