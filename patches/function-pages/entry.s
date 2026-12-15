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

; fp_active: 0 stock, 1 MODS, 2 child grid, 3 child with a fresh MULTI
; press, 4 preview. A preview owns its lifetime and never receives a
; load/save gesture. Only previews opt into the DISMISS callback.
	.equ CHILD, 0x5047
	.equ PREVIEW, 0x5056
	.equ VIEW, 4
	.equ DISMISS, 6
	.equ BACK, 0x424b
	.equ CLOSE, 0x5258    ; RX: close the grid before running the action
	.equ RUN_RX, 7
	.equ DRAW_PAGE, 2
	.equ TURN, 3
	.equ TAP, 4
	.equ HOLD, 5

; INIT counts installed entries, not currently available actions. Older
; key-bus builds ignore our two slots: never expose a grid without input.
_fp_event:
	cmp.b #0, r0l
	bne .Levent
	mov.b r0l, @fp_active:24
	mov.b r0l, @fp_cursor:24
	mov.b r0l, @fp_count:24
	mov.b r0l, @fp_timer:24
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
	beq .Lcancel
	mov.b @fp_active:24, r1l
	cmp.b #1, r1l
	beq .Ldone
	cmp.b #VIEW, r1l
	beq .Ldone                 ; bounded by the preview's own lease
	; Expire between frames, not midway through a stock grid build.
	mov.b @fp_timer:24, r1l
	bne .Ldone
.Lcancel:
	; A held F must not become a shortcut or re-open the grid on release.
	mov.l @held_keys:24, er1
	beq .Lclose
	bset #0, @key_flags:24
.Lclose:
	bclr #7, @popup:24
.Lforget:
	bsr dismiss_view:16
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
	mov.w r0, @-er7
	bsr dismiss_view:16
	mov.w @er7+, r0
	sub.b r1l, r1l
	mov.b r1l, @fp_active:24
	mov.b r0l, @stock_page:24
	jmp @stock_page_save:24

selected_tool:
	mov.b @fp_cursor:24, r1l
	mov.l #fp_tools, er3
.Llookup:
	bsr next_tool:16
	beq .Lmissing
	dec.b r1l
	bpl .Llookup
	mov.l er2, er2
.Lmissing:
	rts

dismiss_view:
	mov.b @fp_active:24, r1l
	cmp.b #VIEW, r1l
	bne .Lnot_view
	mov.b #1, r1l
	mov.b r1l, @fp_active:24
	bsr selected_tool:16
	beq .Lnot_view
	mov.b #DISMISS, r0l
	jmp @er2
.Lnot_view:
	rts

_fp_key:
	mov.b @fp_active:24, r1l
	beq .Lpass:16
	bsr grid_rx:16
	beq .Ldisarm:16
	cmp.b #1, r0l
	bne .Lbutton
	; Let a short F release reach the stock cycle only at the root.
	cmp.b #1, r0h
	bne .Lnot_back
	mov.b @fp_active:24, r1l
	cmp.b #1, r1l
	beq .Lpass:16
.Lback_to_mods:
	bsr dismiss_view:16
	mov.b #1, r1l
	mov.b r1l, @fp_active:24
	bra .Ldrop:16
.Lnot_back:
	cmp.b #2, r0h
	beq .Lforget:16          ; forward long F to close F-LIST
	cmp.b #0, r0h
	beq .Lhandled:16
	bra .Ldisarm:16
.Lbutton:
	cmp.b #0, r0l
	bne .Ldisarm:16
	mov.b @fp_active:24, r1l
	cmp.b #1, r1l
	bne .Lchild
	bset #0, @key_flags:24   ; own the opening push through release
	cmp.b #0, r0h
	bne .Lhandled:16
	bsr selected_tool:16
	beq .Lhandled:16
	mov.b #1, r0l            ; SELECT can clobber ER0-3
	mov.l er2, @-er7
	jsr @er2
	mov.l @er7+, er2
	cmp.w #CLOSE, r0
	bne .Lcheck_preview
	bsr .Lclose:16           ; root, not a preview: ER2 stays valid
	mov.b #RUN_RX, r0l
	bra .Lsend:16
.Lcheck_preview:
	cmp.w #PREVIEW, r0
	bne .Lpicker
	mov.b #VIEW, r1l
	bra .Larm
.Lpicker:
	cmp.w #CHILD, r0
	bne .Lhandled:16
	mov.b #2, r1l
	bra .Larm
.Lchild:
	cmp.b #0, r0h
	bne .Lfinish
	mov.l @held_keys:24, er2
	cmp.l #0x01000000, er2   ; MULTI alone
	bne .Ldisarm
	cmp.b #VIEW, r1l
	beq .Lback_to_mods:16
	mov.b #3, r1l
.Larm:
	mov.b r1l, @fp_active:24
	bra .Lrefresh
.Lfinish:
	cmp.b #3, r1l
	bne .Ldrop
	cmp.b #2, r0h
	bhi .Ldisarm             ; including a second key during MULTI
	; A tap or hold ends the grid before the client checks normal RX.
	bsr selected_tool:16
	beq .Ldisarm
	bset #0, @key_flags:24
	bsr .Lclose:16
	mov.b #TAP, r0l
	cmp.b #1, r0h
	beq .Lsend
	mov.b #HOLD, r0l
.Lsend:
	jsr @er2
	bra .Lhandled
.Ldisarm:
	mov.b @fp_active:24, r1l
	cmp.b #3, r1l
	bne .Ldrop
	mov.b #2, r1l
	mov.b r1l, @fp_active:24
	bra .Ldrop
.Lpass:
	sub.b r0l, r0l
	rts
.Lrefresh:
	mov.b #120, r1l          ; child inactivity in display frames
	mov.b r1l, @fp_timer:24
	bra .Lhandled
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
	bne .Ldisarm:16
	mov.b @fp_active:24, r1l
	cmp.b #1, r1l
	beq .Lroot_turn
	bsr selected_tool:16
	beq .Lhandled
	mov.b #TURN, r0l         ; r0h retains the Key Bus direction
	jsr @er2
	bra .Lrefresh
.Lroot_turn:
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
	beq .Lreturn:16
	cmp.b #1, r0l
	beq .Lmods
	cmp.b #VIEW, r0l
	beq .Lrender_child
	mov.b @fp_timer:24, r0l
	beq .Lrender_child
	dec.b r0l
	mov.b r0l, @fp_timer:24
.Lrender_child:
	bsr selected_tool:16
	beq .Lcancel:16
	mov.l #grid, er1
	mov.b #DRAW_PAGE, r0l
	jsr @er2
	cmp.w #BACK, r0
	bne .Lreturn:16
	mov.b @fp_active:24, r1l
	cmp.b #VIEW, r1l
	bne .Lreturn:16
	bsr dismiss_view:16
.Lmods:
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
