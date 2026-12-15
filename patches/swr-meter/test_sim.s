; Direct calls only. Poison the unused register bits and verify the stack.
	.h8300sx
	.text
	.global _main
	.macro check fn, f, r, flags, expected
	inc.b r4l
	mov.l #0xdeadbe00+\f, er0
	mov.l #0xdeadbe00+\r, er1
	mov.l #0xdead0000+\flags, er2
	jsr @\fn
	cmp.w #\expected, r0
	bne .Lfail:16
	cmp.l er6, er7
	bne .Lfail:16
	.endm
_main:
	mov.l er7, er6
	sub.l er4, er4
	check _swr_corrected, 9, 0, 0, 0xffff
	check _swr_corrected, 10, 0, 0, 0x0a0a
	check _swr_corrected, 128, 26, 0, 0x100f
	check _swr_corrected, 255, 255, 0, 0x6363
	check _swr_corrected, 128, 127, 0, 0x6363
	check _swr_sample, 100, 0, 0x0180, 0x0a0a
	check _swr_sample, 100, 0, 0x0080, 0xffff
	check _swr_sample, 100, 0, 0x0280, 0xffff
	check _swr_sample, 100, 10, 0x0100, 0xffff
	check _swr_sample, 100, 129, 0x01ff, 0xffff
	check _swr_sample, 100, 130, 0x01fd, 0xfefe
	check _swr_sample, 255, 10, 0x0180, 0xffff
	check _swr_sample, 254, 255, 0x0101, 0xffff
	check _swr_sample, 9, 8, 0x0180, 0xffff
	check _swr_sample, 10, 8, 0x0180, 0x5a5a
	check _swr_sample, 109, 89, 0x0180, 0x6363
	check _swr_sample, 109, 89, 0x0181, 0xfefe
	check _swr_sample, 254, 1, 0x0101, 0x0b0a
	check _swr_sample, 254, 127, 0x01fe, 0xfefe
	check _swr_sample, 100, 20, 0x0180, 0x0f0f
	check _swr_sample, 100, 20, 0x0181, 0x100f
	sub.l er0, er0
	rts
.Lfail:
	mov.l er4, er0
	rts
