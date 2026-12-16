; Counted stock dispatch and reply stub. Exercise the real handler, not a
; second parser. tests/test_fk.py checks these pairs against the pinned v1 data.
	.section .bss
	.align 4
	.global cat_cmd_buffer, cat_cmd_param_len, debounced_key_matrix
	.global io_port2
cat_cmd_buffer: .space 60
cat_cmd_param_len: .space 1
	.align 4
debounced_key_matrix: .space 4
	.global tx_abi, tx_call
tx_abi: .space 4
	.global cw_mem_play_rec_flags, dvs_status_flags
cw_mem_play_rec_flags: .space 1
dvs_status_flags: .space 1
pending_owner: .space 1
bad_operation: .space 1
	.global panel_test_mode_flags, key_dispatch_state, scan_status_flags
	.global wait_tuner_flags, atas_active_and_tx_flags
panel_test_mode_flags: .space 1
key_dispatch_state: .space 1
scan_status_flags: .space 1
wait_tuner_flags: .space 1
atas_active_and_tx_flags: .space 1
busy_during_load: .space 1
drop_write: .space 1
io_port2: .space 1

	.section .rodata
fk_pairs:
	.asciz "FK01C,00;", "FK01C,00,FAV,007,01;"
	.asciz "FK01C,01;", "FK01C,01,END;"
	.asciz "FK01A,FAV,A,000;", "FK01A,FAV,A,000,END;"
	.asciz "FK01Q,FAV,B,MENU:1603;", "FK01Q,FAV,B,MENU:1603,Y;"
	.asciz "FK01R,FAV,B;", "FK01V,FAV,B,MENU:1601;"
	.asciz "FK01W,FAV,B,MENU:1603;", "FK01V,FAV,B,MENU:1603;"
	.asciz "FK01R,FAV,B;", "FK01V,FAV,B,MENU:1603;"
	.asciz "FK01W,FAV,B,MENU:1603;", "FK01V,FAV,B,MENU:1603;"
	.asciz "FK01W,FAV,A,FUNC:10;", "FK01V,FAV,A,FUNC:10;"
	.asciz "FK01W,FAV,C,FUNC:36;", "FK01V,FAV,C,FUNC:36;"
	.asciz "FK01W,FAV,B,FUNC:41;", "FK01E,VALUE;"
	.asciz "FK01Q,FAV,B,FUNC:42;", "FK01Q,FAV,B,FUNC:42,N;"
	.asciz "FK01Q,FAV,C,MENU:1624;", "FK01Q,FAV,C,MENU:1624,N;"
	.asciz "FK01W,PAGES,P1B,TOOL:PROFL;", "FK01E,RESOURCE;"
	.asciz "FK01W,ABCDEFGH,ABCDEF,TOOL:ABCDEFGHIJKLMNOPQR;", "FK01E,RESOURCE;"
	.asciz "FK01A,ABCDEFGH,ABCDEF,998;", "FK01E,RESOURCE;"
	.asciz "FK01W,FAV,A,MENU:16-03;", "FK01E,FORMAT;"
	.asciz "FK01W,ABCDEFGH,ABCDEF,TOOL:ABCDEFGHIJKLMNOPQRS;", "FK01E,FORMAT;"
	.asciz "FK01W,ABCDEFGH,ABCDEF,TOOL:ABCDEFGHIJKLMNOPQRSTUVWXYZ;", "FK01E,FORMAT;"
	.asciz "FK01V,FAV,A,FUNC:10;", "FK01E,FORMAT;"
	.asciz "FK02W,INVALID;", "FK01E,VERSION;"
	.asciz "FKW,FAV,A,FUNC:10;", "FK01E,VERSION;"
	.asciz "FK00C,00;", "FK01E,VERSION;"
	.byte 0
fk_busy:
	.asciz "FK01W,FAV,A,FUNC:00;", "FK01E,BUSY;"
	.byte 0
fk_failed:
	.asciz "FK01W,FAV,A,FUNC:00;", "FK01E,SAVE;"
	.asciz "FK01R,FAV,A;", "FK01V,FAV,A,FUNC:10;"
	.byte 0

	.text
	.align 2
	.global cat_send_reply
cat_send_reply:                     ; R0L is the stock send length
	rts

tx_call:
	cmp.b #0, r0l                 ; status only, never start or cancel
	bne .Lbad_operation
	mov.b @pending_owner:24, r0l
	cmp.b r0h, r0l
	beq .Lpending
	sub.b r0l, r0l
	rts
.Lpending:
	mov.b #3, r0l
	rts
.Lbad_operation:
	bset #0, @bad_operation:24
	rts

test_fk:
	mov.b #0xff, r0l
	mov.b r0l, @io_port2:24
	mov.b #18, r6l                 ; return failing case number
	mov.l #fk_pairs, er4
	bsr .Lcases:16
	bne .Lfk_bad:16
	mov.b @fram_write_calls:24, r0l
	cmp.b #3, r0l
	bne .Lfk_bad:16
	mov.l @sim_fram:24, er0
	cmp.l #0x46ca86e4, er0
	bne .Lfk_bad:16
	; Simulate the sequencer leaving idle during the initial SPI read.
	sub.w r0, r0
	mov.w r0, @fav_ram_magic:24
	bset #0, @busy_during_load:24
	mov.l #fk_busy, er4
	bsr .Lcases:16
	bne .Lfk_bad:16
	bclr #0, @busy_during_load:24
	bclr #0, @tx_rx_seq_state:24
	mov.b @fram_write_calls:24, r0l
	cmp.b #3, r0l
	bne .Lfk_bad:16
	; No other busy flags set: each individual bit must block a write.
	.macro reject_busy addr, bit
	bset #\bit, @\addr:24
	mov.l #fk_busy, er4
	bsr .Lcases:16
	bne .Lfk_bad:16
	bclr #\bit, @\addr:24
	.endm
	reject_busy cw_mem_play_rec_flags, 5
	reject_busy cw_mem_play_rec_flags, 6
	reject_busy dvs_status_flags, 6
	reject_busy dvs_status_flags, 7
	reject_busy cw_spot_flags, 2
	; Pending mod request, before the next sequencer poll.
	mov.l #0x54015301, er0
	mov.l er0, @tx_abi:24
	bset #0, @pending_owner:24
	mov.l #fk_busy, er4
	bsr .Lcases:16
	bne .Lfk_bad
	bclr #0, @pending_owner:24
	bset #1, @pending_owner:24
	mov.l #fk_busy, er4
	bsr .Lcases:16
	bne .Lfk_bad
	bclr #1, @pending_owner:24
	bclr #7, @io_port2:24
	mov.l #fk_busy, er4
	bsr .Lcases
	bne .Lfk_bad
	bset #7, @io_port2:24
	bset #0, @drop_write:24
	mov.l #fk_failed, er4
	bsr .Lcases
	bne .Lfk_bad
	bclr #0, @drop_write:24
	mov.b @bad_operation:24, r0l
	bne .Lfk_bad
	sub.b r0l, r0l
	rts
.Lfk_bad:
	mov.b r6l, r0l
	rts

.Lcases:
	mov.b @er4, r0l
	beq .Lreturn_case
	mov.l #cat_cmd_buffer, er1
	mov.b #-2, r0l
.Lstage:
	mov.b @er4+, r0h
	cmp.b #';', r0h
	beq .Lcall
	mov.b r0h, @er1+
	inc.b r0l
	bra .Lstage
.Lcall:
	adds #1, er4
	mov.b r0l, @cat_cmd_param_len:24
	mov.l er7, er5
	jsr @_fav_fk
	cmp.l er7, er5
	bne .Lreturn_case
	mov.l #cat_cmd_buffer, er1
.Lcompare:
	mov.b @er4+, r0h
	beq .Llength
	mov.b @er1+, r2l
	cmp.b r0h, r2l
	bne .Lreturn_case
	dec.b r0l
	bra .Lcompare
.Llength:
	mov.b r0l, r0l
	bne .Lreturn_case
	inc.b r6l
	bra .Lcases
.Lreturn_case:
	rts
