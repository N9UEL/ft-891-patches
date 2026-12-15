; Test image only. Stock has drawn the header and will flush once on
; return. Layout 10 skips the stock softkeys; MAIN yields to overlays.
	.h8300sx
	.text
	.global _session_layout
_session_layout:
	mov.b @grid+1:24, r0l
	cmp.b #10, r0l
	bne .Lstock
	mov.l @grid+3:24, er0
	cmp.l #0x53494d31, er0       ; SIM1
	bne .Lstock
	mov.l #framebuffer, er0
	mov.l #grid+65, er1
	jmp @render:24
.Lstock:
	jmp @layout:24
