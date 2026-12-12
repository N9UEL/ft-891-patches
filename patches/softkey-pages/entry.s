; FT-891 MAIN 01-10: Two-Page Soft-Key Toggle on [F]+[CLAR] (patches/softkey-pages).
;
; Requires key-bus f_chord[4] and f_preview[1]. MAIN hook 0x022f42 adds
; the current page badge. Leaves plain [CLAR] untouched for RIT/XIT.
; Declares conflicts = ["modekeys"] because upstream ft891_modekeys also swaps
; live soft_key_assignments (0xff8cee..0xff8cf0).
;
; Operator behavior:
;   Press [F] + [CLAR] on the normal operating screen to flip between two
;   independent [A]/[B]/[C] soft-key pages (6 quick-access soft keys total).
;   Edit either page using stock F-LIST (long-hold [A]/[B]/[C]); edits are
;   automatically snapshotted into FRAM 0x5807..0x580e on page toggle and
;   synced to stock FRAM (0x16e, 0x170) so the active page survives power cycles.
;
; Handler ABI (called by key-bus f_chord[4]):
;   Input:  r0l = second key code (4 = [CLAR]).
;   Scratch: er0..er3 are saved/restored by key-bus; preserve er4..er6.
;   Return: r0l = 1 if handled, r0l = 0 to fall through to stock.

	.h8300sx
	.section .text
	.align 2

	.global _skp_f_chord
	.global _skp_f_preview
	.global _skp_current_page

; ---------------------------------------------------------------------------
; Internal helper: buf_is_valid
;   Output: r0l = 1 if skp_ram_buf[0..7] has magic 'P', page <= 1, and all
;           6 function IDs <= 42; else 0.
; ---------------------------------------------------------------------------
buf_is_valid:
	mov.b	@skp_ram_buf:24, r0l
	cmp.b	#0x50, r0l		; 'P'
	bne	.Lbiv_bad:8
	mov.b	@skp_ram_buf+1:24, r0l
	cmp.b	#1, r0l
	bhi	.Lbiv_bad:8

	mov.l	#skp_ram_buf+2, er1
	mov.b	#6, r0h
.Lbiv_loop:
	mov.b	@er1+, r0l
	cmp.b	#0x2a, r0l		; <= 42
	bhi	.Lbiv_bad:8
	dec.b	r0h
	bne	.Lbiv_loop:8

	mov.b	#1, r0l
	rts
.Lbiv_bad:
	sub.b	r0l, r0l
	rts

; ---------------------------------------------------------------------------
; Internal helper: ensure_loaded
;   Loads FRAM 0x5807..0x580e into skp_ram_buf (or seeds Page 0 from live
;   soft_key_assignments and Page 1 with WDH/DNR/MON defaults).
; ---------------------------------------------------------------------------
ensure_loaded:
	mov.w	@skp_ram_magic:24, r0
	cmp.w	#0x5047, r0		; 'PG'
	beq	.Lel_done:8

	mov.w	#0x5807, r1
	mov.w	#8, r2
	mov.l	#skp_ram_buf, er3
	jsr	@fram_read_block:24

	jsr	@buf_is_valid:24
	cmp.b	#0, r0l
	bne	.Lel_mark:8

	; Seed with TNR/VOX/SPL fallbacks, then copy valid live keys over
	; them. The second bank still defaults to WDH/DNR/MON (10/15/3).
	mov.l	#0x50000001, er0	; 'P', page 0, TNR, VOX
	mov.l	er0, @skp_ram_buf:24
	mov.l	#0x040a0f03, er0	; SPL, WDH, DNR, MON
	mov.l	er0, @skp_ram_buf+4:24
	mov.l	#skp_ram_buf+2, er2
	jsr	@snapshot_live:24

.Lel_mark:
	mov.w	#0x5047, r0
	mov.w	r0, @skp_ram_magic:24

.Lel_done:
	rts

; er2 points to the destination bank; invalid live IDs keep their fallback.
snapshot_live:
	mov.l	#soft_key_assignments, er1
	mov.b	#3, r0h
.Lsnap_loop:
	mov.b	@er1+, r0l
	cmp.b	#0x2a, r0l
	bhi	.Lsnap_skip:8
	mov.b	r0l, @er2
.Lsnap_skip:
	add.l	#1, er2
	dec.b	r0h
	bne	.Lsnap_loop:8
	rts

; ---------------------------------------------------------------------------
; key-bus f_chord[4] ([F] + [CLAR]): _skp_f_chord
; ---------------------------------------------------------------------------
_skp_f_chord:
	cmp.b	#4, r0l
	bne	.Lpass:16

	mov.b	@wait_display_flags:24, r0l
	btst	#7, r0l			; TX may have started since [F] went down
	bne	.Lpass:16

	mov.b	@panel_special_mode_flags:24, r0l
	and.b	#0x80, r0l
	bne	.Lpass:16

	mov.b	@radio_mode_flags:24, r0l
	and.b	#0x89, r0l
	bne	.Lpass:16

	mov.b	@cw_edit_and_list_flags:24, r0l
	and.b	#0x80, r0l
	bne	.Lpass:16

	mov.b	@panel_list_screen_flags:24, r0l
	and.b	#0x90, r0l
	bne	.Lpass:16

	mov.b	@panel_popup_screen_flags:24, r0l
	and.b	#0xf0, r0l
	bne	.Lpass:16

	jsr	@ensure_loaded:24

	; Snapshot live soft_key_assignments[0..2] into current page bank
	mov.b	@skp_ram_buf+1:24, r0l
	cmp.b	#0, r0l
	beq	.Lcur_p0:8
	mov.l	#skp_ram_buf+5, er2
	bra	.Lsnap:8
.Lcur_p0:
	mov.l	#skp_ram_buf+2, er2

.Lsnap:
	jsr	@snapshot_live:24

	; Flip active_page (0 <-> 1) and load new page into live RAM
	mov.b	@skp_ram_buf+1:24, r0l
	xor.b	#1, r0l
	mov.b	r0l, @skp_ram_buf+1:24
	mov.b	#0x50, r0h
	mov.b	r0h, @skp_ram_buf:24

	cmp.b	#0, r0l
	beq	.Lnext_p0:8
	mov.l	#skp_ram_buf+5, er1
	bra	.Lload:8
.Lnext_p0:
	mov.l	#skp_ram_buf+2, er1

.Lload:
	mov.l	#soft_key_assignments, er2
	mov.b	@er1+, r0l
	mov.b	r0l, @er2+
	mov.b	@er1+, r0l
	mov.b	r0l, @er2+
	mov.b	@er1+, r0l
	mov.b	r0l, @er2+

	; Persist both our 8-byte FRAM bank and stock FRAM soft-key slots
	mov.w	#0x5807, r1
	mov.w	#8, r2
	mov.l	#skp_ram_buf, er3
	jsr	@fram_write_block:24
	jsr	@fram_save_setting_16e:24
	jsr	@fram_save_setting_170:24

	jsr	@panel_popup_aux_close:24
	; Clear any stale focus/toast timer and suppress [F] release
	sub.w	r0, r0
	mov.w	r0, @softkey_focus_timer:24
	mov.b	@cw_edit_and_list_flags:24, r0l
	and.b	#0xfd, r0l
	mov.b	r0l, @cw_edit_and_list_flags:24

	mov.b	@key_event_flags:24, r0l
	or.b	#0x01, r0l
	mov.b	r0l, @key_event_flags:24

	jsr	@beep_long_hold_confirm:24
	mov.b	#1, r0l
	rts

.Lpass:
	sub.b	r0l, r0l
	rts

; ---------------------------------------------------------------------------
; key-bus f_preview[1] ([F] held >= 250 ms): _skp_f_preview
;   Input: er2 = operating payload base (0xff2494).
;   Writes inverted "PG2" (when on Page 0) or "PG1" (when on Page 1) into
;   op_softkey_3 (@(118, er2), above [CLAR]).
; ---------------------------------------------------------------------------
_skp_f_preview:
	mov.l	er2, @-er7
	jsr	@ensure_loaded:24
	mov.l	@er7+, er2

	mov.l	#0x83504732, er0	; inverted PG2, or PG1 from page 2
	mov.b	@skp_ram_buf+1:24, r1l
	sub.b	r1l, r0l
	mov.l	er0, @(118:16, er2)
	mov.w	#0x2020, r0
	mov.w	r0, @(122:16, er2)
	rts

; Wrap the first label formatter. Stock has finished all status badges
; and advanced er2 to payload + 106. Only the normal frame has opcode 0x20.
_skp_current_page:
	jsr	@panel_format_function_label:24
	stm.l	er0-er3, @-er7
	; Scope can reuse the last operating buffer without clearing badges.
	mov.b	@tuner_active_flags:24, r0l
	btst	#1, r0l
	bne	.Lbadge_done:8
	mov.b	@(-107:16, er2), r0l
	cmp.b	#0x20, r0l
	bne	.Lbadge_done:8
	mov.b	@wait_display_flags:24, r0l
	btst	#7, r0l
	bne	.Lbadge_done:8

	; Scan the five left badges bottom up (payload +72..+56).
	sub.l	#34, er2
	mov.b	#5, r1l
.Lbadge_next:
	mov.b	@er2, r0l
	bpl	.Lbadge_free:8
	subs	#4, er2
	dec.b	r1l
	bne	.Lbadge_next:8
	bra	.Lbadge_done:8
.Lbadge_free:
	stm.l	er2-er3, @-er7
	stm.l	er4-er6, @-er7
	jsr	@ensure_loaded:24
	ldm.l	@er7+, er4-er6
	ldm.l	@er7+, er2-er3
	mov.l	#0xa0503120, er0	; centered P1 or P2, not the Shift destination
	mov.b	@skp_ram_buf+1:24, r1l
	add.b	r1l, r0h
	mov.l	er0, @er2
.Lbadge_done:
	ldm.l	@er7+, er0-er3
	rts
