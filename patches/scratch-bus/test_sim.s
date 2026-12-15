; Synthetic RAM with guards. Two clients and one delayed callback.
	.h8300sx
	.data
	.global sb_token, sb_ticks, sb_phase, sb_reason, sb_data
before:	.long 0x5aa55aa5
sb_token:	.long 0
sb_ticks:	.word 0
sb_phase:	.byte 0
sb_reason:	.byte 0
sb_data:	.fill 96,1,0xcc
after:	.long 0x12345678

	.text
	.global _main
	.macro expect value
	cmp.l #\value, er0
	bne .Lfail:16
	cmp.l er6, er7
	bne .Lfail:16
	.endm
	.macro get owner, size, ttl, result
	mov.l #\owner, er0
	mov.l #\size, er1
	mov.l #\ttl, er2
	jsr @_sb_acquire
	expect \result
	.endm
	.macro call func, token, result
	mov.l #\token, er0
	jsr @\func
	expect \result
	.endm
_main:
	mov.l er7, er6
	mov.b #1, r4l
	get 1, 96, 2, 0	; no INIT yet
	sub.l er0, er0
	jsr @_sb_lifecycle
	get 0, 1, 1, 0
	get 255, 1, 1, 0
	get 1, 0, 1, 0
	get 1, 97, 1, 0
	get 1, 96, 0, 0
	get 1, 96, 65536, 0
	mov.b #2, r4l
	get 1, 96, 2, 0x101
	call _sb_inspect, 0x101, 2
	cmp.l #sb_data, er1
	bne .Lfail:16
	mov.b #96, r5l
.Lclear:
	mov.b @er1+, r0l
	bne .Lfail:16
	dec.b r5l
	bne .Lclear
	mov.b #0xab, r0l
	mov.b r0l, @sb_data:24
	mov.b r0l, @sb_data+95:24
	get 1, 96, 1, 0
	get 2, 1, 1, 0
	call _sb_confirm, 0x101, 0
	call _sb_inspect, 0x102, 0
	call _sb_finish, 0x102, 0
	mov.b #3, r4l
	mov.w #1, r0
	jsr @_sb_lifecycle
	call _sb_inspect, 0x101, 2
	mov.w #1, r0
	jsr @_sb_lifecycle
	call _sb_inspect, 0x101, 3
	cmp.l #255, er2
	bne .Lfail:16
	get 2, 1, 1, 0
	call _sb_finish, 0x101, 0
	call _sb_confirm, 0x102, 0
	mov.b @sb_data+95:24, r0l
	cmp.b #0xab, r0l
	bne .Lfail:16
	call _sb_confirm, 0x101, 1
	call _sb_inspect, 0x101, 0
	mov.b #4, r4l
	get 1, 1, 65535, 0x201
	call _sb_confirm, 0x101, 0
	call _sb_finish, 0x101, 0
	call _sb_inspect, 0x101, 0
	mov.b @sb_data:24, r0l
	bne .Lfail:16
	mov.b @sb_data+95:24, r0l
	bne .Lfail:16
	mov.w #0x0702, r0
	jsr @_sb_lifecycle
	mov.w #0x0802, r0
	jsr @_sb_lifecycle
	call _sb_inspect, 0x201, 3
	cmp.l #7, er2
	bne .Lfail:16
	call _sb_confirm, 0x201, 1
	mov.b #5, r4l
	get 254, 44, 50, 0x3fe
	sub.l er1, er1
	call _sb_finish, 0x3fe, 1
	mov.w #0x0702, r0
	jsr @_sb_lifecycle
	call _sb_inspect, 0x3fe, 3
	cmp.l #0, er2
	bne .Lfail:16
	call _sb_confirm, 0x3fe, 1
	call _sb_confirm, 0x3fe, 0
; Simulate the next RAM-clear epoch during cleanup. No automatic resume.
	get 1, 1, 1, 0x401
	mov.w #1, r0
	jsr @_sb_lifecycle
	call _sb_inspect, 0x401, 3
	sub.l er0, er0
	jsr @_sb_lifecycle
	call _sb_inspect, 0x401, 0
	get 2, 96, 1, 0x102
	call _sb_finish, 0x102, 1
	call _sb_confirm, 0x102, 1
	mov.l #0xfffffffe, er0
	mov.l er0, @sb_token:24
	get 1, 1, 1, 0
	mov.l @before:24, er0
	expect 0x5aa55aa5
	mov.l @after:24, er0
	expect 0x12345678
	sub.l er0, er0
	rts
.Lfail:
	mov.b r4l, r0l
	rts
