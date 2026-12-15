	.include "patches/tx-bus/test_stubs.s"
	.global _main
_main:
	mov.b #0x80, r0l
	mov.b r0l, @panel_link:24
	mov.b #1, r0l
	mov.b r0l, @held_keys:24
	mov.b r0l, @stub_band_ok:24
	; Unknown owner or operation cannot start or even run the band check.
	mov.w #0x0301, r0
	jsr @tx_call:24
	mov.w #0x01ff, r0
	jsr @tx_call:24
	mov.b @rx_restores:24, r0l
	bne .Lbad:16
	mov.w #0x0101, r0
	jsr @tx_call:24
	cmp.b #1, r0l
	bne .Lbad:16
	mov.w #0x0202, r0
	jsr @tx_call:24
	mov.w #0x0100, r0
	jsr @tx_call:24
	cmp.b #3, r0l
	bne .Lbad:16
	; An external request cancels only our own request. Preserve stock
	; DATA PTT even as the sequencer retains the power lock.
	mov.b #1, r0l
	mov.b r0l, @stub_ext_ptt:24
	mov.b r0l, @tx_rx_seq_state:24
	jsr @_txb_seq_poll:24
	btst #1, @cw_spot_flags:24
	beq .Lbad
	mov.w #0x0100, r0
	jsr @tx_call:24
	cmp.b #2, r0l
	bne .Lbad
	mov.w #0x0101, r0
	jsr @tx_call:24
	cmp.b #0, r0l
	bne .Lbad
	mov.b @rx_restores:24, r0l
	cmp.b #1, r0l
	bne .Lbad
	; A point cannot steal the draining lock. Quick Tune cannot cancel it.
	sub.b r0l, r0l
	mov.b r0l, @stub_ext_ptt:24
	mov.b r0l, @held_keys:24
	mov.w #0x0201, r0
	jsr @tx_call:24
	cmp.b #0, r0l
	bne .Lbad:16
	mov.b r0l, @tx_rx_seq_state:24
	jsr @_txb_seq_poll:24
	mov.w #0x0201, r0
	jsr @tx_call:24
	mov.w #0x0102, r0
	jsr @tx_call:24
	mov.w #0x0200, r0
	jsr @tx_call:24
	cmp.b #3, r0l
	bne .Lbad
	mov.w @txb_ticks:24, r0
	cmp.w #25, r0
	bne .Lbad
	mov.w #0x0202, r0
	jsr @tx_call:24
	cmp.b #2, r0l
	bne .Lbad
	sub.l er0, er0
	rts
.Lbad:
	mov.b #1, r0l
	rts
