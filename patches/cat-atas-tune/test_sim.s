; H8SX CPU simulator harness for patches/cat-atas-tune/entry.s.
; Stubs record which stock routine the handler reached (marker) and what it
; passed (seen). Exit 0 passes; any other exit is the failing case number.

	.h8300sx
	.data
	.align 2
	.global cat_cmd_buffer, radio_mode_flags, atas_active_and_tx_flags
	.global atas_manual_ctrl_flags, tx_rx_seq_state, atas_seq_state
cat_cmd_buffer:
	.ascii "AC"
	.space 58
menu_sel: .byte 0
radio_mode_flags: .byte 0
atas_active_and_tx_flags: .byte 0
atas_manual_ctrl_flags: .byte 0
tx_rx_seq_state: .byte 0
atas_seq_state: .byte 0
marker: .byte 0
seen: .byte 0

	.text
	.align 2
	.global atas_get_tuner_select, cat_cmd_ac_stock, cat_send_error
	.global cat_send_reply, atas_tune_key_toggle, atas_abort_to_stop_state
	.global _main

; Markers: 0 none, 1 stock AC, 2 ?;, 3 reply, 4 start, 5 abort.
atas_get_tuner_select:
	mov.b	@menu_sel:24, r0l
	and.b	#7, r0l
	cmp.b	#2, r0l
	rts
cat_cmd_ac_stock:
	mov.b	r3l, @seen:24
	mov.b	#1, r0l
	bra	.Lmark
cat_send_error:
	mov.b	#2, r0l
	bra	.Lmark
cat_send_reply:
	mov.b	r0l, @seen:24
	mov.b	#3, r0l
	bra	.Lmark
atas_tune_key_toggle:
	bset	#7, @atas_active_and_tx_flags:24
	mov.b	#4, r0l
	bra	.Lmark
atas_abort_to_stop_state:
	bclr	#5, @atas_active_and_tx_flags:24
	mov.b	#8, r0l
	mov.b	r0l, @atas_seq_state:24
	mov.b	#5, r0l
.Lmark:
	mov.b	r0l, @marker:24
	rts

	.macro put name, value
	mov.b	#\value, r0l
	mov.b	r0l, @\name:24
	.endm

	; One AC request. P2/P3 are ASCII codes (0x30 = '0').
	.macro req sel, len, p2, p3, flags=0, manual=0, seq=0, mode=0, txrx=0
	inc.b	r4l
	put	menu_sel, \sel
	put	cat_cmd_buffer+2, 0x30
	put	cat_cmd_buffer+3, \p2
	put	cat_cmd_buffer+4, \p3
	put	cat_cmd_buffer+5, 0xee	; stale: AC; leaves +5 as it was
	put	atas_active_and_tx_flags, \flags
	put	atas_manual_ctrl_flags, \manual
	put	atas_seq_state, \seq
	put	radio_mode_flags, \mode
	put	tx_rx_seq_state, \txrx
	put	marker, 0
	put	seen, 0xee
	mov.b	#\len, r3l
	jsr	@_cat_atas_ac:24
	cmp.l	er6, er7
	bne	.Lfail:16
	.endm

	.macro is name, value
	mov.b	@\name:24, r0l
	cmp.b	#\value, r0l
	bne	.Lfail:16
	.endm

_main:
	mov.l	er7, er6
	sub.b	r4l, r4l

	; Other tuner selections reach stock with the length untouched.
	req	0, 3, 0x32, 0x33
	is	marker, 1
	is	seen, 3
	req	1, 0, 0x30, 0x30, flags=0xa0
	is	marker, 1
	is	seen, 0
	req	3, 3, 0x30, 0x32
	is	marker, 1
	req	1, 3, 0x32, 0x32
	is	marker, 1

	; Starts on idle receive: AC023, AC002, AC012; upper menu bits ignored.
	req	0xfa, 3, 0x32, 0x33
	is	marker, 4
	is	atas_active_and_tx_flags, 0x80
	req	2, 3, 0x30, 0x32
	is	marker, 4
	req	2, 3, 0x31, 0x32
	is	marker, 4
	req	2, 3, 0x32, 0x33, mode=0x7f
	is	marker, 4

	; A start while one is queued or running changes nothing.
	req	2, 3, 0x32, 0x33, flags=0x80
	is	marker, 0
	is	atas_active_and_tx_flags, 0x80
	req	2, 3, 0x30, 0x32, flags=0x20, seq=4, txrx=3
	is	marker, 0
	is	atas_active_and_tx_flags, 0x20

	; Refusals: manual jog, cooldown, alignment, not idle receive.
	req	2, 3, 0x32, 0x33, flags=0x20, manual=0x80
	is	marker, 2
	req	2, 3, 0x32, 0x33, seq=8
	is	marker, 2
	req	2, 3, 0x32, 0x33, mode=0x80
	is	marker, 2
	req	2, 3, 0x32, 0x33, txrx=1
	is	marker, 2
	req	2, 3, 0x30, 0x32, txrx=3
	is	marker, 2
	is	atas_active_and_tx_flags, 0

	; Stop: abort a running tune, drop a queued start, refuse a jog.
	req	2, 3, 0x32, 0x30, flags=0x20, seq=4, txrx=3
	is	marker, 5
	is	atas_seq_state, 8
	is	atas_active_and_tx_flags, 0
	req	2, 3, 0x30, 0x30, flags=0x30
	is	marker, 5
	is	atas_active_and_tx_flags, 0x10
	req	2, 3, 0x32, 0x30, flags=0x81
	is	marker, 0
	is	atas_active_and_tx_flags, 0x01
	req	2, 3, 0x30, 0x30, flags=0x20, manual=0x80
	is	marker, 2
	is	atas_active_and_tx_flags, 0x20

	; Jog and unknown ATAS values are refused; other plain values are stock.
	req	2, 3, 0x32, 0x31
	is	marker, 2
	req	2, 3, 0x32, 0x32
	is	marker, 2
	req	2, 3, 0x32, 0x34
	is	marker, 2
	req	2, 3, 0x30, 0x31
	is	marker, 1
	is	seen, 3
	req	2, 3, 0x30, 0x33
	is	marker, 1
	req	2, 4, 0x32, 0x33
	is	marker, 1
	is	seen, 4

	; Read: AC020; idle, AC023; queued or tuning, AC020; during a jog.
	req	2, 0, 0x39, 0x39
	is	marker, 3
	is	seen, 6
	is	cat_cmd_buffer, 0x41
	is	cat_cmd_buffer+1, 0x43
	is	cat_cmd_buffer+2, 0x30
	is	cat_cmd_buffer+3, 0x32
	is	cat_cmd_buffer+4, 0x30
	is	cat_cmd_buffer+5, 0x3b
	req	2, 0, 0x39, 0x39, flags=0x80
	is	cat_cmd_buffer+4, 0x33
	req	2, 0, 0x39, 0x39, flags=0x20
	is	cat_cmd_buffer+4, 0x33
	is	cat_cmd_buffer+3, 0x32
	req	2, 0, 0x39, 0x39, flags=0x20, manual=0x80
	is	cat_cmd_buffer+4, 0x30
	is	marker, 3

	; Exhaustive vectors: walk every combination in test_vectors.s, first
	; dimension slowest, like an odometer (vec_count holds the digits).
	; Each block of the last five dimensions is hashed and compared with the
	; C model's hash for that block. Exit 250: a block hash differs (its
	; index is in vec_block); exit 251: the stack moved.
.Lvec:
	mov.l	#vec_count, er1
	mov.l	#vec_vals, er2
	mov.l	#vec_dest, er3
	mov.b	#9, r4h
.Lvec_load:
	mov.l	@er2+, er5		; this dimension's value table
	mov.b	@er1+, r0l		; its current digit
	extu.w	r0
	extu.l	er0
	add.l	er0, er5
	mov.b	@er5, r0l
	mov.l	@er3+, er5		; where the value goes
	mov.b	r0l, @er5
	dec.b	r4h
	bne	.Lvec_load
	put	cat_cmd_buffer+2, 0x30
	put	cat_cmd_buffer+5, 0xee	; stale: AC; leaves +5 as it was
	put	marker, 0
	put	seen, 0xee
	mov.b	@vec_len_in:24, r3l
	jsr	@_cat_atas_ac:24
	cmp.l	er6, er7
	bne	.Lvec_stack:16

	; FNV-1a over the bytes in vec_out, in the order test_host.c hashes.
	mov.l	@vec_h:24, er2
	mov.l	#vec_out, er3
	mov.l	#16777619, er1
	mov.b	#11, r4h
.Lvec_hash:
	mov.l	@er3+, er5
	mov.b	@er5, r0l
	xor.b	r0l, r2l
	mulu.l	er1, er2
	dec.b	r4h
	bne	.Lvec_hash
	mov.l	er2, @vec_h:24

	; Advance the odometer from the last dimension.
	mov.b	#8, r4h
.Lvec_inc:
	mov.b	r4h, r0l
	extu.w	r0
	extu.l	er0
	mov.l	#vec_count, er1
	add.l	er0, er1
	mov.l	#vec_size, er2
	add.l	er0, er2
	mov.b	@er1, r0h
	inc.b	r0h
	mov.b	@er2, r5l
	cmp.b	r5l, r0h
	beq	.Lvec_wrap
	mov.b	r0h, @er1
	cmp.b	#4, r4h
	blo	.Lvec_block		; carry reached a block dimension
	bra	.Lvec:16
.Lvec_wrap:
	sub.b	r0h, r0h
	mov.b	r0h, @er1
	mov.b	r4h, r4h
	beq	.Lvec_last		; the slowest digit wrapped: all done
	dec.b	r4h
	bra	.Lvec_inc
.Lvec_last:
	mov.b	#0xff, r4h
.Lvec_block:
	mov.w	@vec_block:24, r0
	extu.l	er0
	shll.l	#2, er0
	mov.l	#vec_hash, er1
	add.l	er0, er1
	mov.l	@er1, er1
	mov.l	@vec_h:24, er2
	cmp.l	er1, er2
	bne	.Lvec_fail
	mov.w	@vec_block:24, r0
	inc.w	#1, r0
	mov.w	r0, @vec_block:24
	mov.l	#0x811c9dc5, er2
	mov.l	er2, @vec_h:24
	cmp.b	#0xff, r4h
	bne	.Lvec:16
	cmp.w	#vec_blocks, r0
	bne	.Lvec_fail

	sub.l	er0, er0
	rts
.Lvec_fail:
	mov.b	#250, r0l
	rts
.Lvec_stack:
	mov.b	#251, r0l
	rts
.Lfail:
	mov.b	r4l, r0l
	rts

	.data
	.align 2
vec_h:	.long 0x811c9dc5
vec_block:	.word 0
vec_count:	.byte 0, 0, 0, 0, 0, 0, 0, 0, 0
vec_len_in:	.byte 0

	.section .rodata
	.align 2
; Destinations in vec_vals order (see test_host.c).
vec_dest:
	.long	menu_sel, vec_len_in, cat_cmd_buffer+3, cat_cmd_buffer+4
	.long	atas_active_and_tx_flags, atas_manual_ctrl_flags
	.long	atas_seq_state, radio_mode_flags, tx_rx_seq_state
; Bytes hashed after each request.
vec_out:
	.long	marker, seen, atas_active_and_tx_flags, atas_manual_ctrl_flags
	.long	atas_seq_state, radio_mode_flags, tx_rx_seq_state
	.long	cat_cmd_buffer+2, cat_cmd_buffer+3, cat_cmd_buffer+4
	.long	cat_cmd_buffer+5

	.include "patches/cat-atas-tune/test_vectors.s"
