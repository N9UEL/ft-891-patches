; Sim linker places .data at 0x40000 (inside the callback address range).
	.h8300sx
	.data
	.global lc_handlers, lc_initialized, lc_pending, dial_motion_flags
lc_handlers:
	.long client_a, -1, 0, 0x40001, 0x60000, 0x3fffe, -1, client_b
client_a:
	mov.b #0xa0, r1l
	bra .Lrecord
client_b:
	mov.b #0xb0, r1l
.Lrecord:
	or.b r1l, r0l
	mov.l @out:24, er2
	mov.w r0, @er2
	adds #2, er2
	mov.l er2, @out:24
	cmp.b #0xa2, r0l
	bne .Lclobber
	mov.b #9, r0l	; cancel while handling CANCEL: defer one pass
	jsr @_lc_cancel
.Lclobber:
	sub.l er0, er0
	sub.l er1, er1
	sub.l er2, er2
	sub.l er3, er3
	rts
	.align 2
out:	.long log
log:	.space 48
lc_initialized:	.byte 0
lc_pending:	.byte 0
dial_motion_flags:	.byte 0
calls:	.byte 0

	.text
	.global scheduler_and_timers_task, _main
scheduler_and_timers_task:
	mov.b @calls:24, r0l
	inc.b r0l
	mov.b r0l, @calls:24
	mov.l #0x1234, er0
	mov.l #1, er1
	mov.l #2, er2
	mov.l #3, er3
	ldc #0x09, ccr
	rts
	.macro pass
	mov.l #0x89abcdef, er5
	mov.l er4, @-er7
	jsr @_lc_scheduler
	stc ccr, r5l
	cmp.l #0x89abcd09, er5
	bne .Lstackfail:16
	mov.l @er7+, er5
	cmp.l er5, er4
	bne .Lfail:16
	cmp.l #0x1234, er0
	bne .Lfail:16
	cmp.l #1, er1
	bne .Lfail:16
	cmp.l #2, er2
	bne .Lfail:16
	cmp.l #3, er3
	bne .Lfail:16
	cmp.l er6, er7
	bne .Lfail:16
	.endm
	.macro events offset, value
	mov.l @log+\offset:24, er0
	cmp.l #\value, er0
	bne .Lfail:16
	.endm
_main:
	mov.l er7, er6
	mov.b #1, r4l
	pass
	pass
	events 0, 0x00a000b0
	events 4, 0
	mov.b #2, r4l
	mov.b #1, r0l
	mov.b r0l, @dial_motion_flags:24
	pass
	events 4, 0x00a100b1
	mov.b #3, r4l
	sub.b r0l, r0l
	jsr @_lc_cancel
	mov.b #7, r0l
	jsr @_lc_cancel
	mov.b #8, r0l
	jsr @_lc_cancel
	pass
	events 8, 0x07a207b2
	events 12, 0x07a307b3
	events 16, 0x00a100b1
	events 20, 0
	mov.b #4, r4l
	sub.b r0l, r0l
	mov.b r0l, @dial_motion_flags:24
	pass
	events 20, 0x09a209b2
	events 24, 0x09a309b3
	mov.b @calls:24, r0l
	cmp.b #5, r0l
	bne .Lfail
	sub.l er0, er0
	rts
.Lstackfail:
	adds #4, er7
.Lfail:
	mov.l #1, er0
	rts
