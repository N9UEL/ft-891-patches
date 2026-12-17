; Fixed 8-byte jump table at 0x46000 for optional FK page/multi owners.
; 46000: same idle gate; 46004: stock word check/save, preserving owner state.
	.h8300sx
	.text
	.align 2
	jmp @fk_idle:24
	jmp @fk_stock_entry:24
