; Fixed 8-byte FKH1 entry trampoline at 0x46200 (after FKH1 marker at 0x461fc).
	.h8300sx
	.text
	.align 2
	.global fk_pages_binding, fk_hybrid_stable
fk_pages_binding:
	jmp @fk_pages_binding_impl:24
fk_hybrid_stable:
	jmp @fk_hybrid_stable_impl:24
