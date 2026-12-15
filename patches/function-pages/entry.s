; MAIN 01-10. The stock page and its cursor stay valid underneath MODS.
	.h8300sx
	.text
	.global _fp_event, _fp_cycle, _fp_turn, _fp_key, _fp_frame

; ER3 iterates immutable tool slots. Return the next callback in ER2 or 0.
next_tool:
	cmp.l #fp_tools+24, er3
	bhs .Lend
	mov.l @er3+, er2
	cmp.l #0x40000, er2
	blo next_tool
	cmp.l #0x60000, er2
	bhs next_tool
	btst #0, r2l
	bne next_tool
	mov.l er2, er2
	rts
.Lend:
	sub.l er2, er2
	rts

; INIT counts installed entries, not currently available actions. Older
; key-bus builds ignore our two slots: never expose a grid without input.
_fp_event:
	cmp.b #0, r0l
	bne .Levent
	mov.b r0l, @fp_active:24
	mov.b r0l, @fp_cursor:24
	mov.b r0l, @fp_count:24
	mov.l @key_bus_api:24, er1
	cmp.l #0x4b425431, er1   ; KBT1: turn and extended phases
	bne .Ldone
	mov.l #fp_tools, er3
.Lcount:
	bsr next_tool
	beq .Lpublish
	inc.b r0l
	bra .Lcount
.Lpublish:
	mov.b r0l, @fp_count:24
	rts
.Levent:
	mov.b @fp_active:24, r1l
	beq .Ldone
	cmp.b #1, r0l
	bne .Lcancel
	bsr grid_rx:16
	bne .Ldone
.Lcancel:
	; A held F must not become a shortcut or re-open the grid on release.
	mov.l @held_keys:24, er1
	beq .Lclose
	bset #0, @key_flags:24
.Lclose:
	bclr #7, @popup:24
.Lforget:
	sub.b r0l, r0l
	mov.b r0l, @fp_active:24
.Ldone:
	rts

; Z clear only while the RX function grid has focus. Recheck at input,
; rather than relying on the timing of the slow lifecycle notification.
grid_rx:
	mov.b @popup:24, r1l
	and.b #0xf8, r1l
	cmp.b #0x80, r1l
	bne .Lno
	mov.b @radio_mode:24, r1l
	and.b #0x89, r1l
	bne .Lno
	mov.b @panel_list:24, r1l
	and.b #0x90, r1l
	bne .Lno
	mov.b @special_mode:24, r1l
	and.b #0x82, r1l
	bne .Lno
	btst #7, @cw_edit:24
	bne .Lno
	btst #7, @wait_flags:24
	bne .Lno
	mov.b @tx_seq:24, r1l
	bne .Lno
	mov.b #1, r1l
	rts
.Lno:
	sub.b r1l, r1l
	rts

; Stock has already skipped disabled pages. Defer only the wrap to zero.
_fp_cycle:
	cmp.b #0, r0l
	bne .Lstock
	mov.b @fp_active:24, r1l
	bne .Lstock
	mov.b @fp_count:24, r1l
	beq .Lstock
	bsr grid_rx:16
	beq .Lstock
	mov.b #1, r1l
	mov.b r1l, @fp_active:24
	rts
.Lstock:
	sub.b r1l, r1l
	mov.b r1l, @fp_active:24
	mov.b r0l, @stock_page:24
	jmp @stock_page_save:24

_fp_key:
	mov.b @fp_active:24, r1l
	beq .Lpass
	bsr grid_rx:16
	beq .Ldrop
	cmp.b #1, r0l
	bne .Lbutton
	; Let a short F release reach the stock cycle. Long F closes the
	; grid, so clear ownership before forwarding. Never run F chords.
	cmp.b #1, r0h
	beq .Lpass
	cmp.b #2, r0h
	beq .Lforget:16
	cmp.b #0, r0h
	beq .Lhandled
	bra .Ldrop
.Lbutton:
	; Own the gesture even if the screen disappears before key-up.
	bset #0, @key_flags:24
	cmp.w #0, r0             ; MULTI (0), initial press (0) only
	bne .Lhandled
	mov.b @fp_cursor:24, r1l
	mov.l #fp_tools, er3
.Llookup:
	bsr next_tool:16
	beq .Lhandled
	dec.b r1l
	bpl .Llookup
	mov.b #1, r0l            ; SELECT: inert subscribers only for now
	jsr @er2
	bra .Lhandled
.Lpass:
	sub.b r0l, r0l
	rts
.Ldrop:
	bset #0, @key_flags:24
.Lhandled:
	mov.b #1, r0l
	rts

_fp_turn:
	mov.b @fp_active:24, r1l
	beq .Lpass
	bsr grid_rx:16
	beq .Lhandled
	mov.l @held_keys:24, er2
	bne .Ldrop
	mov.b @fp_count:24, r1h
	mov.b @fp_cursor:24, r1l
	; Like the stock grid, step once per routed movement. The raw delta
	; is not a detent count (RadioSim reports four counts per click).
	btst #2, r0h
	beq .Lforward
	cmp.b #0, r1l
	bne .Lback
	mov.b r1h, r1l
.Lback:
	dec.b r1l
	bra .Lsave
.Lforward:
	inc.b r1l
	cmp.b r1h, r1l
	blo .Lsave
	sub.b r1l, r1l
.Lsave:
	mov.b r1l, @fp_cursor:24
	bra .Lhandled

; Keep the common operating payload. Replace only the 109-byte grid block
; in the function-screen builder, before stock comparison and transmission.
_fp_frame:
	jsr @stock_build_grid:24
	mov.b @fp_active:24, r0l
	beq .Lreturn
	stm.l er4-er6, @-er7
	mov.l #grid, er5
	mov.b @fp_cursor:24, r0l
	mov.b r0l, @er5
	sub.l er1, er1
	mov.b @fp_count:24, r1l
	mov.b @(layouts:32,er1), r0l
	mov.b r0l, @(1,er5)
	mov.l #heading, er1
	add.l #3, er5
	mov.b #16, r0l
.Ltitle:
	mov.b @er1+, r0h
	mov.b r0h, @er5
	adds #1, er5
	dec.b r0l
	bne .Ltitle
	mov.l er5, er1
	mov.b #90, r0l
	sub.b r0h, r0h
.Lwipe:
	mov.b r0h, @er1
	adds #1, er1
	dec.b r0l
	bne .Lwipe
	mov.l #fp_tools, er4
	mov.b #3, r6l
.Ldraw:
	mov.l er4, er3
	bsr next_tool:16
	beq .Ldrawn
	mov.l er3, er4
	mov.l er5, er1
	sub.b r0l, r0l           ; DRAW: ER1 points to one six-byte cell
	jsr @er2
	add.l #6, er5
	dec.b r6l
	bne .Ldraw
	add.l #12, er5           ; second row starts at wire slot 5
	bra .Ldraw
.Ldrawn:
	ldm.l @er7+, er4-er6
.Lreturn:
	rts

	.section .rodata
layouts: .byte 5, 5, 5, 10, 3, 3, 2
heading: .ascii "MODS            "
