; Run the real decision and commit path against counting stock stubs.
	.h8300sx
	.data
	.global phase, key_flags, wait_flags, mox, spot, radio_mode
	.global trigger, popup, cat_control, sideband_flags, timer, tx_state
	.global dial_prev, dial_raw, multi_prev, multi_raw, dial_delta, grid
	.global mode_cursor, bfo, phdr, port2
	.align 2
phase: .byte 2
	.align 2
timer: .word 0
dial_delta: .word 60
key_flags: .byte 0
wait_flags: .byte 0
mox: .byte 0
spot: .byte 0
radio_mode: .byte 0
trigger: .byte 0
popup: .byte 32
cat_control: .byte 0
sideband_flags: .byte 0x80
tx_state: .byte 0
dial_prev: .byte 0
dial_raw: .byte 20
multi_prev: .byte 0
multi_raw: .byte 4
mode_cursor: .byte 0
bfo: .byte 0xa4
phdr: .byte 0
port2: .byte 0xff
applied: .byte 0
saved: .byte 0
permit: .byte 0
grid: .space 110
	.text
	.global _main, stock_tick, open_timer, short_timer, step_wrap, save_cursor
	.global close_mode, close_band, dial_done, step_band, build_mode, apply_mode
	.global prepare_mode, beep, refresh, save_menu
open_timer:
short_timer:
step_wrap:
save_cursor:
dial_done:
step_band:
build_mode:
beep:
refresh:
	rts
stock_tick:
	bra .Lfail:16
close_mode:
close_band:
	bclr #5, @popup:24
	rts
prepare_mode:
	bld #0, @permit:24
	rts
apply_mode:
	mov.b r0l, @applied:24
	rts
save_menu:
	mov.b @saved:24, r0l
	inc.b r0l
	mov.b r0l, @saved:24
	rts
	.macro check addr, expected
	mov.b @\addr:24, r0l
	cmp.b #\expected, r0l
	bne .Lfail:16
	.endm
	.macro click
	sub.w r0, r0
	jsr @_select_key
	cmp.b #1, r0l
	bne .Lfail:16
	.endm
_main:
	mov.l er7, er6
	jsr @_select_open
	check phase, 0xff
	check dial_delta+1, 0
	check dial_prev, 20
	check multi_prev, 4
	click
	check phase, 1
	check timer+1, 150
	check key_flags, 1
	mov.w #0x0100, r0
	jsr @_select_key
	check phase, 1
	jsr @_select_frame
	check grid, 1
	check grid+1, 10
	check grid+25, 4
	click                       ; mode validation denied
	check saved, 0
	check applied, 0
	check bfo, 0xa4
	bset #0, @permit:24
	bset #5, @popup:24
	jsr @_select_open
	click
	click
	check bfo, 0xa6
	check saved, 1
	check applied, 1
	check popup, 0
	bset #5, @popup:24
	jsr @_select_open
	click
	click                       ; same choice: no extra Menu save
	check saved, 1
	bset #5, @popup:24
	jsr @_select_open
	click
	bclr #7, @port2:24         ; interrupt well before expiry
	jsr @_select_tick
	check popup, 0
	check phase, 0xff
	check saved, 1
	cmp.l er6, er7
	bne .Lfail
	sub.b r0l, r0l
	rts
.Lfail:
	mov.b #1, r0l
	rts
