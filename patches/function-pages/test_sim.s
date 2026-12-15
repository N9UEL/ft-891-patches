; Sparse table, last slot, cancellation, failure with a legacy input bus.
	.h8300sx
	.data
	.global fp_tools, fp_active, fp_count, fp_cursor, key_bus_api
	.global popup, key_flags, held_keys, radio_mode, cw_edit, panel_list
	.global special_mode, wait_flags, tx_seq, stock_page, grid
fp_tools: .long -1, tool, 0, 0x40001, 0x60000, tool
key_bus_api: .long 0
held_keys: .long 0

tool:
	cmp.b #0, r0l
	beq .Ldraw
	mov.b r0l, @picked:24
	sub.l er2, er2             ; callback scratch, not a preserved pointer
	cmp.b #7, r0l
	bne .Lresult
	btst #7, @popup:24
	beq .Lresult
	bclr #0, @picked:24        ; RUN_RX arrived before close
.Lresult:
	mov.w @request:24, r0
	rts
.Ldraw:
	mov.b #5, r0l
	mov.b r0l, @er1
	rts
	.align 2
request: .word 0x5047
fp_active: .byte 0
fp_cursor: .byte 0
fp_count: .byte 0
	.global fp_timer
fp_timer: .byte 0
popup: .byte 0x80
key_flags: .byte 0
radio_mode: .byte 0
cw_edit: .byte 0
panel_list: .byte 0
special_mode: .byte 0
wait_flags: .byte 0
tx_seq: .byte 0
stock_page: .byte 2
picked: .byte 0
grid: .space 109
	.text
	.global stock_page_save, stock_build_grid, _main
stock_page_save:
stock_build_grid:
	rts
	.macro check addr, expected
	mov.b @\addr:24, r0l
	cmp.b #\expected, r0l
	bne .Lfail:16
	.endm
_main:
	sub.w r0, r0
	jsr @_fp_event
	check fp_count, 0
	mov.l #0x4b425431, er0
	mov.l er0, @key_bus_api:24
	sub.w r0, r0
	jsr @_fp_event
	check fp_count, 2
	sub.w r0, r0
	jsr @_fp_cycle
	check stock_page, 2
	check fp_active, 1
	mov.w #0x0404, r0
	jsr @_fp_turn
	check fp_cursor, 1
	jsr @_fp_frame
	check grid, 1
	check grid+1, 5
	check grid+19, 5
	check grid+25, 5
	check picked, 0
	sub.w r0, r0
	jsr @_fp_key
	check picked, 1
	check key_flags, 1
	check fp_active, 2
	check fp_timer, 120
	; Opening hold, repeat and release are not child actions.
	mov.w #0x0200, r0
	jsr @_fp_key
	mov.w #0x0400, r0
	jsr @_fp_key
	mov.w #0x0100, r0
	jsr @_fp_key
	mov.w #0x0500, r0
	jsr @_fp_key
	check picked, 1
	check fp_active, 2
	; A fresh press arms the action. Another key disarms it.
	mov.b #1, r0l
	mov.b r0l, @held_keys:24
	sub.w r0, r0
	jsr @_fp_key
	check fp_active, 3
	mov.w #0x0306, r0
	jsr @_fp_key
	mov.w #0x0100, r0
	jsr @_fp_key
	check fp_active, 2
	check picked, 1
	; Short F backs up one level (picker) without losing the tool cursor.
	mov.w #0x0101, r0
	jsr @_fp_key
	check fp_active, 1
	check fp_cursor, 1
	check popup, 0x80
	; Preview turns go to the child; F synchronously notifies it exactly
	; on exit, without waiting for a lifecycle tick or a display frame.
	mov.w #0x5056, r0
	mov.w r0, @request:24
	sub.w r0, r0
	jsr @_fp_key
	check fp_active, 4
	sub.l er0, er0
	mov.l er0, @held_keys:24
	jsr @_fp_turn
	check picked, 3
	check fp_cursor, 1
	mov.w #0x0101, r0
	jsr @_fp_key
	check picked, 6
	check fp_active, 1
	sub.b r0l, r0l
	mov.b r0l, @key_flags:24
	mov.b #2, r0l
	mov.b r0l, @held_keys:24
	jsr @_fp_event
	check key_flags, 1
	check fp_active, 0
	check popup, 0
	; SELECT returning RX closes both grid states, not the key gesture.
	mov.b #0x80, r0l
	mov.b r0l, @popup:24
	sub.w r0, r0
	mov.b r0l, @key_flags:24
	jsr @_fp_cycle
	mov.w #0x5258, r0
	mov.w r0, @request:24
	mov.b #1, r0l
	mov.b r0l, @held_keys:24
	sub.w r0, r0
	jsr @_fp_key
	cmp.b #1, r0l
	bne .Lfail
	check picked, 7
	check fp_active, 0
	check key_flags, 1
	check popup, 0
	check stock_page, 2
	sub.l er0, er0
	rts
.Lfail:
	mov.l #1, er0
	rts
