; Optional Function Pages bridge (SKA2: 15 slots, 0..11 mode P1, 12..14 P2).
; No synthetic ID enters a stock slot.
	.h8300sx
	.text
	.global _skp_bind, mods_label, mods_press

; SKA2 at 0x45e00. R0H = physical key, R0L = requested code. Return
; R0H = success, R0L = absolute destination (0..14) for the result banner.
_skp_bind:
	stm.l er4-er6, @-er7
	mov.w r0, r4
	jsr @skp_ensure_loaded:24
	mov.b r4h, r5l
	sub.b r6l, r6l
	cmp.b #4, r5l
	beq .Ldeny:16
	cmp.b #5, r5l
	bne .Lab
	dec.b r5l
.Lab:
	add.b #-2, r5l
	cmp.b #2, r5l
	bhi .Ldeny
	mov.b r5l, r0l
	jsr @record:24
	mov.b r0h, r6l
	mov.b r4l, r0l
	bsr resolve:16
	mov.l er1, er1
	beq .Ldeny
	jsr @rx_common:24
	beq .Ldeny
	mov.b @panel_popup_screen_flags:24, r0l
	and.b #0xf8, r0l
	cmp.b #0x80, r0l
	bne .Ldeny
	bsr single_key:16
	beq .Ldeny
	mov.b r5l, r0l
	jsr @record:24
	mov.b r0h, r1l
	mov.b #0x4d, r1h
	mov.b r4l, r0h
	mov.b r4l, r0l
	not.b r0l
	mov.w @er3, r2
	cmp.w r1, r2
	bne .Lsave
	mov.w @(2,er3), r2
	cmp.w r0, r2
	beq .Lsuccess
.Lsave:
	mov.w r1, @er3
	mov.w r0, @(2,er3)
	jsr @write_record:24
.Lsuccess:
	mov.b #1, r0h
	bra .Lresult
.Ldeny:
	sub.b r0h, r0h
.Lresult:
	mov.b r6l, r0l
	ldm.l @er7+, er4-er6
	rts

; Both callers have already decoded A/B/C. Check all four matrix bytes
; and fail closed on loss of link, a competing source or secondary mode.
single_key:
	mov.b @panel_link:24, r0l
	and.b #0x90, r0l
	cmp.b #0x80, r0l
	bne .Lblocked
	btst #7, @scan_flags:24
	bne .Lblocked
	btst #7, @quick_flags:24
	bne .Lblocked
	btst #0, @vfo_temp_and_tx_flags:24
	bne .Lblocked
	mov.l #0x04000000, er0
	cmp.b #0, r5l
	beq .Lmatrix
	mov.l #0x08000000, er0
	cmp.b #1, r5l
	beq .Lmatrix
	mov.l #0x20000000, er0
.Lmatrix:
	mov.l @held_keys:24, er1
	cmp.l er0, er1
	bne .Lblocked
	mov.b #1, r0l
	rts
.Lblocked:
	sub.b r0l, r0l
	rts

mods_press:
	btst #3, @panel_popup_screen_flags:24
	bne .Lblocked
	bsr single_key:16
	beq .Lblocked
	mov.b r6l, r0l
	mov.b #1, r0h
	bra .Ldispatch
resolve:
	sub.b r0h, r0h
.Ldispatch:
	sub.l er1, er1
	cmp.b #0xa0, r0l
	blo .Lreturn
	cmp.b #0xff, r0l
	beq .Lreturn
	mov.l @fp_marker:24, er2
	cmp.l #0x46504131, er2      ; FPA1
	bne .Lreturn
	jmp @fp_action:24
.Lreturn:
	rts

mods_label:
	mov.l er2, @-er7
	bsr resolve:16
	mov.l @er7+, er2
	mov.l er1, er1
	bne .Lcopy
	mov.l #unavailable, er1
.Lcopy:
	mov.b #6, r0l
.Lbyte:
	mov.b @er1+, r0h
	mov.b r0h, @er2+
	dec.b r0l
	bne .Lbyte
	rts

	.section .rodata
unavailable: .byte 3
	.ascii "N/A  "
