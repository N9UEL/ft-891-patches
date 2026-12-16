; H8SX CPU simulator test harness for patches/softkey-pages/entry.s.
;
; Verifies real H8SX assembly execution in GNU h8300-elf-run:
;   1. Cold first-boot [F]+[CLAR] snapshots live [A]/[B]/[C] into Page 0,
;      loads Page 1 defaults (WDH/DNR/MON), persists both our FRAM bank
;      (0x5807..0x580e) and stock FRAM (0x16e/0x170), clears focus timer,
;      suppresses [F] release, and confirms with beep.
;   2. Stock F-LIST edits made on Page 1 are captured on toggle back to Page 0.
;   3. Cold reboot preserves active page & both custom banks from FRAM.
;   4. The badge skips an occupied slot and preserves the label cursor.
;   5. Guarded modes (Menu, F-LIST, Alignment, non-[CLAR] key) return r0l == 0.

	.h8300sx

	.section .bss
	.align 4
	.global wait_display_flags
wait_display_flags: .space 1
	.global tuner_active_flags
tuner_active_flags: .space 1
	.global panel_special_mode_flags
panel_special_mode_flags:
	.space 1
	.global radio_mode_flags
radio_mode_flags:
	.space 1
	.global panel_popup_screen_flags
panel_popup_screen_flags:
	.space 1
	.global cw_edit_and_list_flags
cw_edit_and_list_flags:
	.space 1
	.global panel_list_screen_flags
panel_list_screen_flags:
	.space 1
	.global key_event_flags
key_event_flags:
	.space 1
	.global soft_key_assignments
soft_key_assignments:
	.space 3
	.align 2
	.global softkey_focus_timer
softkey_focus_timer:
	.space 2

	.align 2
	.global skp_ram_magic
skp_ram_magic:
	.space 2
	.global skp_ram_buf
skp_ram_buf:
	.space 8

	.align 4
sim_fram:
	.space 8
fram_read_calls:
	.space 1
fram_write_calls:
	.space 1
save_16e_calls:
	.space 1
save_170_calls:
	.space 1
beep_confirm_calls:
	.space 1
	.align 4
	.space 3
sim_opcode: .space 1
sim_payload:
	.space 132

	.align 4
	.global skp_records, skp_prompt, skp_ticks, skp_shown, skp_press, skp_shift
skp_records: .space 24
skp_prompt: .space 2
skp_ticks: .space 1
skp_shown: .space 1
skp_press: .space 1
skp_shift: .space 1
	.global skp_hint
skp_hint: .space 1
	.align 4
sim_records: .space 24
	.global cat_cmd_buffer, fk_idle, fk_stock_binding
cat_cmd_buffer: .space 60
faults: .space 1
fk_case: .space 1
	.global fp_marker, fp_action, held_keys, panel_link, scan_flags, quick_flags
	.global fp_tools, fp_descriptors, fp_count
fp_tools: .space 24
fp_descriptors: .space 56
fp_count: .space 1
	.align 4
fp_marker: .space 4
held_keys: .space 4
panel_link: .space 1
scan_flags: .space 1
quick_flags: .space 1
invocations: .space 1
record_writes: .space 1
	.global fav_api_marker, fav_preview_ptr, key_hold_a_ptr
fav_api_marker: .space 4
fav_preview_ptr: .space 4
key_hold_a_ptr: .space 4
	.global menu_list_group, menu_selected_index, menu_cursor_row
menu_list_group: .space 200
menu_selected_index: .space 1
menu_cursor_row: .space 1
	.global tx_rx_seq_state
tx_rx_seq_state: .space 1
	.global mox_flags
mox_flags: .space 1
	.global cw_spot_flags
cw_spot_flags: .space 1
	.global cat_control_flags
cat_control_flags: .space 1
	.global io_phdr
io_phdr: .space 1
	.global vfo_temp_and_tx_flags
vfo_temp_and_tx_flags: .space 1
	.global panel_test_mode_flags
panel_test_mode_flags: .space 1
	.global panel_tx_trigger_flags
panel_tx_trigger_flags: .space 1
	.align 4
	.space 3
	.global panel_operating_frame
panel_operating_frame: .space 183

	.section .text
	.align 2
	.global panel_operating_continue, panel_build_menu_screen
	.global panel_popup_aux_timer_noop, fav_api_recall
fp_action:
	sub.l er1, er1
	cmp.b #0xa1, r0l
	bne .Lunknown
	mov.l #test_label, er1
	cmp.b #1, r0h
	bne .Lunknown
	mov.b @invocations:24, r0l
	inc.b r0l
	mov.b r0l, @invocations:24
.Lunknown:
	rts
test_label:
	.byte 5
	.ascii "QTUNE"
panel_operating_continue:
panel_build_menu_screen:
panel_popup_aux_timer_noop:
	rts
fav_api_recall:
	bra	.Lbad_fram:16	; absent marker: must never call

	.global panel_format_function_label
panel_format_function_label:
	add.l	#6, er2
	rts

	.global fram_read_block
fram_read_block:
	btst #0, @faults:24
	beq .Lnot_busy
	bset #0, @tx_rx_seq_state:24
.Lnot_busy:
	cmp.w #0x5b8c, r1
	bne .Lp1a
	cmp.w #4, r2
	bne .Lbad_fram:16
	mov.l #sim_records+12, er1
	mov.b #4, r0h
	bra .Lfr_loop
.Lp1a:
	cmp.w	#0x5b80, r1
	bne	.Lold_read:8
	cmp.w #4, r2
	bne .Lrecords
	mov.l #sim_records, er1
	mov.b #4, r0h
	bra .Lfr_loop
.Lrecords:
	cmp.w	#24, r2
	bne	.Lbad_fram:16
	mov.l	#sim_records, er1
	mov.b	#24, r0h
	bra	.Lfr_loop:8
.Lold_read:
	cmp.w	#0x5807, r1
	bne	.Lbad_fram:16
	cmp.w	#8, r2
	bne	.Lbad_fram:16
	mov.b	@fram_read_calls:24, r0l
	inc.b	r0l
	mov.b	r0l, @fram_read_calls:24
	mov.l	#sim_fram, er1
	mov.b	#8, r0h
.Lfr_loop:
	mov.b	@er1+, r0l
	mov.b	r0l, @er3+
	dec.b	r0h
	bne	.Lfr_loop:16
	rts

	.global fram_write_block
fram_write_block:
	btst #1, @faults:24
	bne .Ldrop
	cmp.w #0x580c, r1           ; P2A only, bank already initialized
	bne .Lblock
	cmp.w #1, r2
	bne .Lbad_fram:16
	mov.b @er3, r0l
	mov.b r0l, @sim_fram+5:24
	btst #2, @faults:24
	beq .Ldrop
	bset #0, @tx_rx_seq_state:24
	rts
.Lblock:
	cmp.w	#0x5b80, r1
	bne	.Lold_write:8
	cmp.w	#4, r2
	bne	.Lbad_fram:16
	mov.b @record_writes:24, r0l
	inc.b r0l
	mov.b r0l, @record_writes:24
	btst #3, @faults:24         ; cache and FRAM agree on the wrong ID
	beq .Lcopy_record
	mov.l #0x4d00a05f, er0
	mov.l er0, @er3
.Lcopy_record:
	mov.l	#sim_records, er1
	mov.b	#4, r0h
	bra	.Lfw_loop:8
.Lold_write:
	cmp.w	#0x5807, r1
	bne	.Lbad_fram:16
	cmp.w	#8, r2
	bne	.Lbad_fram:16
	mov.b	@fram_write_calls:24, r0l
	inc.b	r0l
	mov.b	r0l, @fram_write_calls:24
	mov.l	#sim_fram, er1
	mov.b	#8, r0h
.Lfw_loop:
	mov.b	@er3+, r0l
	mov.b	r0l, @er1+
	dec.b	r0h
	bne	.Lfw_loop:16
.Ldrop:
	rts

.Lbad_fram:
	mov.b	#99, r0l
	rts

	.global fram_save_setting_16e
fram_save_setting_16e:
	mov.b	@save_16e_calls:24, r0l
	inc.b	r0l
	mov.b	r0l, @save_16e_calls:24
	rts

	.global fram_save_setting_170
fram_save_setting_170:
	mov.b	@save_170_calls:24, r0l
	inc.b	r0l
	mov.b	r0l, @save_170_calls:24
	rts

	.global beep_long_hold_confirm
beep_long_hold_confirm:
	mov.b	@beep_confirm_calls:24, r0l
	inc.b	r0l
	mov.b	r0l, @beep_confirm_calls:24
	rts

	.global panel_popup_aux_close
panel_popup_aux_close:
	sub.b	r0l, r0l
	mov.b	r0l, @panel_popup_screen_flags:24
	rts

reset_flags:
	sub.b	r0l, r0l
	mov.b	r0l, @panel_special_mode_flags:24
	mov.b	r0l, @radio_mode_flags:24
	mov.b	r0l, @panel_popup_screen_flags:24
	mov.b	r0l, @cw_edit_and_list_flags:24
	mov.b	r0l, @panel_list_screen_flags:24
	mov.b	r0l, @key_event_flags:24
	rts

	.global _main
_main:
	; Uninitialized FRAM (0xff x 8) & cold RAM magic
	mov.l	#0xffffffff, er0
	mov.l	er0, @sim_fram:24
	mov.l	er0, @sim_fram+4:24
	sub.w	r0, r0
	mov.w	r0, @skp_ram_magic:24

	jsr	@reset_flags
	mov.b	#4, r0l			; SPL
	mov.b	r0l, @soft_key_assignments:24
	mov.b	#7, r0l			; NAR
	mov.b	r0l, @soft_key_assignments+1:24
	mov.b	#0, r0l			; TNR
	mov.b	r0l, @soft_key_assignments+2:24
	mov.w	#150, r0
	mov.w	r0, @softkey_focus_timer:24
	mov.b	#0x02, r0l
	mov.b	r0l, @cw_edit_and_list_flags:24

	mov.b	#0x80, r0l
	mov.b	r0l, @wait_display_flags:24
	mov.b	#4, r0l
	jsr	@_skp_f_chord
	cmp.b	#0, r0l
	bne	.Lfail_1:16
	mov.b	@fram_write_calls:24, r0l
	bne	.Lfail_1:16
	mov.b	r0l, @wait_display_flags:24
	mov.b	#8, r0l
	mov.b	r0l, @panel_popup_screen_flags:24
	; === Test 1: First [F]+[CLAR] snapshots Page 0 & loads Page 1 defaults ===
	mov.b	#4, r0l
	jsr	@_skp_f_chord
	cmp.b	#1, r0l
	bne	.Lfail_1:16
	mov.b	@panel_popup_screen_flags:24, r0l
	bne	.Lfail_1:16
	mov.b	@soft_key_assignments:24, r0l
	cmp.b	#10, r0l		; WDH
	bne	.Lfail_1:16
	mov.b	@soft_key_assignments+1:24, r0l
	cmp.b	#15, r0l		; DNR
	bne	.Lfail_1:16
	mov.b	@soft_key_assignments+2:24, r0l
	cmp.b	#3, r0l			; MON
	bne	.Lfail_1:16
	mov.b	@sim_fram:24, r0l
	cmp.b	#0x50, r0l		; 'P'
	bne	.Lfail_2:16
	mov.b	@sim_fram+1:24, r0l
	cmp.b	#1, r0l			; active_page = 1
	bne	.Lfail_2:16
	mov.b	@sim_fram+2:24, r0l
	cmp.b	#4, r0l			; Page 0 saved SPL
	bne	.Lfail_2:16
	mov.w	@softkey_focus_timer:24, r0
	cmp.w	#0, r0
	bne	.Lfail_2:16
	mov.b	@save_16e_calls:24, r0l
	cmp.b	#1, r0l
	bne	.Lfail_2:16
	mov.b	@save_170_calls:24, r0l
	cmp.b	#1, r0l
	bne	.Lfail_2:16

	; The lowest left slot already shows MON, so P2 belongs above it.
	mov.b	#0x20, r0l
	mov.b	r0l, @sim_opcode:24
	mov.l	#0xc04d4f4e, er0
	mov.l	er0, @sim_payload+72:24
	mov.l	#sim_payload+100, er2
	jsr	@_skp_current_page
	cmp.l	#sim_payload+106, er2
	bne	.Lfail_2:16
	mov.l	@sim_payload+72:24, er0
	cmp.l	#0xc04d4f4e, er0
	bne	.Lfail_2:16
	mov.l	@sim_payload+68:24, er0
	cmp.l	#0xa0503220, er0
	bne	.Lfail_2:16

	; === Test 2: Edit Page 1 [B]=30 (SPD), toggle back to Page 0 ===
	mov.b	#30, r0l
	mov.b	r0l, @soft_key_assignments+1:24
	mov.b	#4, r0l
	jsr	@_skp_f_chord
	cmp.b	#1, r0l
	bne	.Lfail_3:16
	mov.b	@fram_read_calls:24, r0l
	cmp.b	#1, r0l			; cache hit
	bne	.Lfail_3:16
	mov.b	@sim_fram+1:24, r0l
	cmp.b	#0, r0l
	bne	.Lfail_3:16
	mov.b	@sim_fram+6:24, r0l
	cmp.b	#30, r0l		; Page 1 edit saved
	bne	.Lfail_3:16
	mov.b	@soft_key_assignments:24, r0l
	cmp.b	#4, r0l
	bne	.Lfail_3:16
	mov.b	@soft_key_assignments+1:24, r0l
	cmp.b	#7, r0l
	bne	.Lfail_3:16

	; === Test 3: Cold reboot while on Page 0, edit [A]=31, toggle to Page 1 ===
	sub.w	r0, r0
	mov.w	r0, @skp_ram_magic:24
	mov.b	#31, r0l
	mov.b	r0l, @soft_key_assignments:24
	mov.b	#4, r0l
	jsr	@_skp_f_chord
	cmp.b	#1, r0l
	bne	.Lfail_4:16
	mov.b	@fram_read_calls:24, r0l
	cmp.b	#2, r0l
	bne	.Lfail_4:16
	mov.b	@sim_fram+2:24, r0l
	cmp.b	#31, r0l
	bne	.Lfail_4:16
	mov.b	@soft_key_assignments+1:24, r0l
	cmp.b	#30, r0l
	bne	.Lfail_4:16

	; === Test 4: Guards and non-[CLAR] key pass through (r0l == 0) ===
	mov.b	#2, r0l			; [A]
	jsr	@_skp_f_chord
	cmp.b	#0, r0l
	bne	.Lfail_5:16

	mov.b	#0x80, r0l		; F-LIST open
	mov.b	r0l, @panel_popup_screen_flags:24
	mov.b	#4, r0l
	jsr	@_skp_f_chord
	cmp.b	#0, r0l
	bne	.Lfail_5:16

	jsr	@reset_flags
	mov.b	#0x08, r0l		; Menu open
	mov.b	r0l, @radio_mode_flags:24
	mov.b	#4, r0l
	jsr	@_skp_f_chord
	cmp.b	#0, r0l
	bne	.Lfail_5:16

	; === Test 5: _skp_f_preview shows inverted "PG1" (on Page 1) and "PG2" (on Page 0) ===
	mov.l	#sim_payload, er2
	jsr	@_skp_f_preview
	mov.b	@sim_payload+118:24, r0l
	cmp.b	#0x83, r0l
	bne	.Lfail_5:16
	mov.b	@sim_payload+119:24, r0l
	cmp.b	#0x50, r0l		; 'P'
	bne	.Lfail_5:16
	mov.b	@sim_payload+120:24, r0l
	cmp.b	#0x47, r0l		; 'G'
	bne	.Lfail_5:16
	mov.b	@sim_payload+121:24, r0l
	cmp.b	#0x31, r0l		; '1' (currently on Page 1)
	bne	.Lfail_5:16

	jsr	@reset_flags
	mov.b	#4, r0l
	jsr	@_skp_f_chord		; flip back to Page 0
	mov.l	#sim_payload, er2
	jsr	@_skp_f_preview
	mov.b	@sim_payload+121:24, r0l
	cmp.b	#0x32, r0l		; '2' (currently on Page 0)
	bne	.Lfail_5:16

	; Menu tap only previews. Require a rendered header and a deliberate
	; second tap. Keep 16-03 out of both the live slots and the old bank.
	jsr	@reset_flags
	mov.b	#8, r0l
	mov.b	r0l, @radio_mode_flags:24
	mov.b	#0x86, r0l
	mov.b	r0l, @menu_selected_index:24
	jsr	@tap_a
	mov.b	@sim_records:24, r0l
	bne	.Lfail_6:16
	jsr	@_skp_menu_frame
	mov.l	@menu_list_group:24, er0
	cmp.l	#0x50312041, er0	; P1 A
	bne	.Lfail_6:16
	mov.b	#200, r0l
	mov.b	r0l, @skp_ticks:24
	jsr	@tap_a
	mov.l	@sim_records:24, er0
	cmp.l	#0x4b008679, er0
	bne	.Lfail_6:16
	jsr	@reset_flags
	jsr	@_skp_tick
	mov.b	@skp_ticks:24, r0l
	bne	.Lfail_6:16
	mov.b	r0l, @skp_shift:24
	jsr	@_skp_labels
	mov.l	@panel_operating_frame+101:24, er0
	cmp.l	#0x03484650, er0	; HFP
	bne	.Lfail_6:16
	sub.b	r0l, r0l
	mov.b	r0l, @menu_selected_index:24
	mov.w	#2, r0
	jsr	@_skp_key
	mov.b	@menu_selected_index:24, r0l
	cmp.b	#0x86, r0l
	bne	.Lfail_6:16
	jsr	@_skp_save_a
	mov.l	@sim_records:24, er0
	cmp.l	#0xffffffff, er0
	bne	.Lfail_6:16
	jsr @reset_flags
	mov.l #0x46504131, er0
	mov.l er0, @fp_marker:24
	mov.l #0x04000000, er0
	mov.l er0, @held_keys:24
	mov.b #0x80, r0l
	mov.b r0l, @panel_link:24
	mov.b r0l, @panel_popup_screen_flags:24
	mov.w #0x02a1, r0
	jsr @_skp_bind
	mov.w #0x02a1, r0
	jsr @_skp_bind              ; idempotent
	mov.w #0x02a2, r0
	jsr @_skp_bind              ; uninstalled
	mov.l @sim_records:24, er0
	cmp.l #0x4d00a15e, er0
	bne .Lfail_6:16
	sub.w r0, r0
	mov.w r0, @skp_ram_magic:24
	jsr @reset_flags
	jsr @_skp_labels
	mov.l @panel_operating_frame+101:24, er0
	cmp.l #0x05515455, er0
	bne .Lfail_6:16
	mov.b @invocations:24, r0l
	bne .Lfail_6:16
	mov.w #2, r0
	jsr @_skp_key
	mov.w #0x0102, r0
	jsr @_skp_key
	mov.w #0x0202, r0
	jsr @_skp_key
	mov.w #0x0302, r0
	jsr @_skp_key
	bset #0, @skp_records+3:24  ; damaged inverse
	mov.w #2, r0
	jsr @_skp_key
	jsr @_skp_labels
	mov.l @panel_operating_frame+101:24, er0
	cmp.l #0x034e2f41, er0
	bne .Lfail_6:16
	mov.b @invocations:24, r0l
	cmp.b #1, r0l
	bne .Lfail_6:16
	mov.b @record_writes:24, r0l
	cmp.b #3, r0l               ; menu save, stock restore, MODS save
	bne .Lfail_6:16
	bra .Ltest_pages:16

tap_a:
	mov.w	#2, r0
	jsr	@_skp_key
	mov.w	#0x102, r0
	jmp	@_skp_key
.Lfail_6:
	mov.b	#6, r0l
	rts

.Lfail_1:
	mov.b	#1, r0l
	rts
.Lfail_2:
	mov.b	#2, r0l
	rts
.Lfail_3:
	mov.b	#3, r0l
	rts
.Lfail_4:
	mov.b	#4, r0l
	rts
.Lfail_5:
	mov.b	#5, r0l
	rts

; Stubs for the two handler services. Only inactive functions and Menu
; overrides here: no access to a live stock pair is permitted.
fk_stock_binding:
	mov.b #0xff, r0l
	rts
fk_idle:
	mov.b @tx_rx_seq_state:24, r0l
	xor.b #1, r0l
	rts
.Ltest_pages:
	.macro binding request, expected
	mov.b @fk_case:24, r0l
	inc.b r0l
	mov.b r0l, @fk_case:24
	mov.w #\request, r1
	jsr @fk_pages_binding:24
	cmp.b #\expected, r0l
	bne .Lfail_7:16
	.endm
	binding 0xff00, 0xff        ; damaged M in cache is not its hidden ID
	binding 0x8600, 0xff        ; stale overlay disagrees with FRAM
	bclr #0, @skp_records+3:24
	binding 0xff00, 0xa0        ; known dynamic suffix, no invocation
	bset #0, @faults:24
	binding 0x8600, 0xfe        ; late busy after SPI preflight
	bclr #0, @tx_rx_seq_state:24
	binding 0xc003, 0xfe
	bclr #0, @tx_rx_seq_state:24
	bclr #0, @faults:24
	mov.b @record_writes:24, r0l
	cmp.b #3, r0l
	bne .Lfail_7:16
	bset #1, @faults:24
	binding 0x8600, 0xff        ; dropped override write, invalidate cache
	binding 0xff00, 0xa0
	binding 0xc003, 0xff        ; dropped bank byte cannot appear live
	bclr #1, @faults:24
	binding 0xc003, 0xc0
	binding 0xff03, 0xc0
	; A valid but stale bank must not overwrite a neighbor or change owner.
	bset #0, @sim_fram+1:24
	binding 0xc103, 0xff
	bclr #0, @sim_fram+1:24
	; Busy between saving the new hidden ID and clearing the override:
	; SAVE, not BUSY or success. Keep the actual shortcut intact.
	mov.l #0x4d03a25d, er0
	mov.l er0, @sim_records+12:24
	mov.l er0, @skp_records+12:24
	bset #2, @faults:24
	binding 0xc103, 0xff
	bclr #2, @faults:24
	bclr #0, @tx_rx_seq_state:24
	binding 0xff03, 0xa0
	mov.b @sim_fram+5:24, r0l
	cmp.b #1, r0l
	bne .Lfail_7:16
	mov.l @sim_records+12:24, er0
	cmp.l #0x4d03a25d, er0
	bne .Lfail_7:16
	binding 0x8600, 0x86
	binding 0x8600, 0x86
	mov.b @record_writes:24, r0l
	cmp.b #4, r0l
	bne .Lfail_7:16
	; A late busy transition or a dropped M save cannot succeed. Verify
	; decoded IDs as well as the shared a0 response tag. No retries.
	.macro save_action request, expected
	mov.w #\request, r1
	jsr @fk_action_binding:24
	cmp.b #\expected, r0l
	bne .Lfail_7:16
	.endm
	bset #0, @faults:24
	save_action 0xa100, 0xfe
	bclr #0, @tx_rx_seq_state:24
	bclr #0, @faults:24
	bset #1, @faults:24
	save_action 0xa100, 0xff
	bclr #1, @faults:24
	binding 0xff00, 0x86
	save_action 0xa100, 0xa0
	save_action 0xa100, 0xa0
	mov.l @sim_records:24, er0
	cmp.l #0x4d00a15e, er0
	bne .Lfail_7:16
	mov.b @record_writes:24, r0l
	cmp.b #5, r0l
	bne .Lfail_7:16
	bset #3, @faults:24
	save_action 0xa200, 0xff
	bclr #3, @faults:24
	mov.b @invocations:24, r0l
	cmp.b #1, r0l
	bne .Lfail_7:16
	sub.b r0l, r0l
	rts
.Lfail_7:
	mov.b @fk_case:24, r0l
	add.b #7, r0l
	rts
