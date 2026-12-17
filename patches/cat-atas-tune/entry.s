; FT-891 MAIN 01-10: CAT ATAS-120A tune through AC.
;
; Stock AC (cat_cmd_ac, 0x01990E) only drives an external tuner such as the
; FC-50: every write first checks that Menu 16-15 TUNER SELECT is EXTERNAL,
; so with ATAS selected it answers ?; and a CAT client can't start a tune.
; The front-panel TNR key can, through atas_tune_key_toggle (0x01DF56).
;
; This handler replaces cat_handler_table[1] (0x0193B8) and adds the ATAS
; case. Everything it doesn't handle goes to the stock handler unchanged.
;
; Requests with Menu 16-15 = ATAS:
;
;   AC023;  AC002;  AC012;   start, like a TNR press on an idle ATAS
;   AC020;  AC000;           abort a tune, or drop a queued start
;   AC;                      AC023; while requested or tuning, else AC020;
;   AC021;  AC022;           ?; (jog is not offered)
;
; AC023/AC020 are the FT-710 ATAS forms (P2 = 2 selects ATAS). AC002 is what
; Hamlib sends for Tune and AC012 is what flrig sends to an FT-891. P1 is
; ignored, as in stock. A write that's accepted sends no reply, as in stock.
;
; Entry contract (stock cat_command_dispatch, 0x0193A0):
;   r3l = parameter length: the characters between "AC" and ";".
;   cat_cmd_buffer holds the request: "AC" at +0, P1 at +2, P2 at +3,
;   P3 at +4. Case is already folded to upper case.
;   cat_control_flags bit 6 is set for the whole dispatch, which marks the
;   request as CAT-sourced and keeps stock beeps quiet.
;   A plain rts returns to the dispatcher, the same as stock handlers.
;
; Register use: r0 only. Every path to the stock handler leaves r3l and the
; stack exactly as the dispatcher passed them, so the tail jump is invisible.

	.h8300sx
	.section .text
	.align 2
	.global _cat_atas_ac

_cat_atas_ac:
	; Only ATAS is ours. OFF, EXTERNAL and LAMP get byte-for-byte stock
	; behavior, including stock's habit of reading P3 alone (with an FC-50,
	; AC021/AC020/AC022 still mean tuner on/off/tune).
	jsr	@atas_get_tuner_select:24	; Z = ATAS (clobbers r0l only)
	bne	.Lstock

	; Length 0 is a read (AC;). Length 3 is a write (ACxyz;). Leave every
	; other length to stock, which answers ?;.
	cmp.b	#0, r3l
	beq	.Lread:16			; beyond a short branch's reach
	cmp.b	#3, r3l
	bne	.Lstock

	; Decode the write. P2 = '2' selects the FT-710 ATAS commands; any other
	; P2 keeps the FT-891 meaning, where only P3 matters.
	mov.b	@cat_cmd_buffer+4:24, r0l	; P3
	mov.b	@cat_cmd_buffer+3:24, r0h	; P2
	cmp.b	#'2', r0h
	bne	.Lplain
	cmp.b	#'3', r0l			; AC023: ATAS tuning start
	beq	.Lstart
	cmp.b	#'0', r0l			; AC020: ATAS tuning stop
	beq	.Lstop
	bra	.Lerror				; AC021/AC022 jog, or unknown

.Lplain:
	; FT-891 form: P3 '2' = tuning start, P3 '0' = tuner off. With ATAS,
	; "off" means stop. P3 '1' (tuner on) has no ATAS meaning, so it
	; falls through to stock, which answers ?; exactly as before.
	cmp.b	#'2', r0l			; AC002 / AC012: tuning start
	beq	.Lstart
	cmp.b	#'0', r0l			; AC000: tuner off / stop
	beq	.Lstop

.Lstock:
	; Hand the request to stock untouched (r3l and the stack as received).
	; With ATAS selected, stock rejects every write with ?;.
	jmp	@cat_cmd_ac_stock:24
.Lerror:
	; Stock ?; reply, then return to the dispatcher.
	jmp	@cat_send_error:24

; ---------------------------------------------------------------------------
; Start. Queue the same request a TNR press queues, but only when a tune
; can begin cleanly from idle receive. The ATAS sequencer (main-loop task)
; picks the request up from state 0 and runs the whole stock tune: motor,
; 10 W cap, overcurrent stop, cooldown and saving the tuned frequency. If
; this frequency is already tuned, stock completes without transmitting.
; ---------------------------------------------------------------------------
.Lstart:
	; A manual UP/DOWN jog owns the motor. TNR beeps an error here too.
	btst	#7, @atas_manual_ctrl_flags:24
	bne	.Lerror

	; Already queued (bit 7) or running (bit 5)? Accept and do nothing.
	; A second start must not restart the search, and the stock toggle
	; would abort a running tune, which is the opposite of what was asked.
	mov.b	@atas_active_and_tx_flags:24, r0l
	and.b	#0xa0, r0l			; bit 7 queued start, bit 5 busy
	bne	.Ldone

	; Not busy, but the sequencer isn't idle: after an abort it sits in
	; the cooldown state for a moment. A panel press there would queue a
	; start silently; over CAT, refuse it so the client knows to retry.
	mov.b	@atas_seq_state:24, r0l
	bne	.Lerror

	; Never start a transmitting tune from service alignment.
	btst	#7, @radio_mode_flags:24
	bne	.Lerror

	; Idle receive only: TX/RX sequencer state 0. Refuse while keyed or
	; while the sequencer is switching between TX and RX.
	mov.b	@tx_rx_seq_state:24, r0l
	bne	.Lerror

	; Everything is idle and ATAS is selected, so the stock toggle takes
	; its start branch: it sets the queued-start bit for state 0.
	jsr	@atas_tune_key_toggle:24
.Ldone:
	rts					; accepted: no reply, as in stock

; ---------------------------------------------------------------------------
; Stop. Abort a running tune the way TNR does; otherwise just make sure no
; start is waiting. Stop never needs idle receive: it's how a client gets
; the carrier off.
; ---------------------------------------------------------------------------
.Lstop:
	; Leave a manual jog to the panel controls that started it.
	btst	#7, @atas_manual_ctrl_flags:24
	bne	.Lerror

	; Running: use the stock TNR abort. It stops the motor, drops the TX
	; request, clears tuned-valid and enters cooldown. This entry skips the
	; error beep, and its rts returns straight to the dispatcher.
	btst	#5, @atas_active_and_tx_flags:24
	beq	.Lcancel
	jmp	@atas_abort_to_stop_state:24

.Lcancel:
	; Not running: drop a start the sequencer hasn't taken yet. If none is
	; queued this changes nothing, and the stop is still accepted.
	bclr	#7, @atas_active_and_tx_flags:24
	rts					; accepted: no reply, as in stock

; ---------------------------------------------------------------------------
; Read (AC;). Answer in the FT-710 ATAS form: AC023; while a tune is queued
; or running, AC020; otherwise. A manual jog also sets busy, but it isn't a
; tune, so it reads as AC020;. Hamlib reports the tuner as on only when P3
; is '1', and flrig treats P3 >= '2' as tuning, so both read this sensibly.
; ---------------------------------------------------------------------------
.Lread:
	mov.b	#'0', r0l			; assume idle
	btst	#7, @atas_manual_ctrl_flags:24
	bne	.Lanswer			; jogging: report idle
	mov.b	@atas_active_and_tx_flags:24, r0h
	and.b	#0xa0, r0h			; queued start or busy?
	beq	.Lanswer
	mov.b	#'3', r0l			; tuning

.Lanswer:
	; Build "AC02x;" in place, as stock builds its own AC answer. "AC" is
	; already at +0. P1/P2 go in with one word store (+2 is even). Then
	; send six bytes through the stock reply path, which copies the buffer
	; to the SCI4 transmit buffer and returns to the dispatcher.
	mov.b	r0l, @cat_cmd_buffer+4:24	; P3
	mov.w	#0x3032, r0			; P1 '0', P2 '2'
	mov.w	r0, @cat_cmd_buffer+2:24
	mov.b	#';', r0l
	mov.b	r0l, @cat_cmd_buffer+5:24
	mov.b	#6, r0l				; reply length: "AC02x;"
	jmp	@cat_send_reply:24
