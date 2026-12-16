; FKM1. Only called by Menu Favorites' FK handler after its idle RX gate.
; +0: Q/W eligibility, R0L = encoded entry, Z set if denied. +4: R/W,
; R1L = dial, R1H = validated entry or ff (read). Return the effective
; entry, fe BUSY or ff SAVE. The handler has saved ER4..6.
	.h8300sx
	.text
	.align 2
	.global fk_multi_valid, fk_multi_owner
fk_multi_valid:
	jmp @entry_is_valid:24
fk_multi_owner:
	mov.w r1, r4
	mov.b r1l, r6l
	extu.w r6
	extu.l er6
	add.l #cat_cmd_buffer+49, er6
	mov.w @im_ram_magic:24, r0
	cmp.w #0x1d1e, r0
	bne .Lcold
	; A panel edit is authoritative for R, but never overwrite a stale
	; sibling or acknowledge an unpersisted value on W.
	mov.l #im_ram_buf, er3
	bsr .Lvalid:16
	beq .Lfailed:16
	mov.l @im_ram_buf:24, er5
	and.l #0xffffff00, er5        ; exclude toast state
	mov.l er5, @cat_cmd_buffer+48:24
	cmp.b #0xff, r4h
	beq .Lresult:16
	bsr .Lcompare:16
	bne .Lfailed:16
	bsr .Llive_matches:16
	bne .Lfailed:16
	bra .Lloaded
.Lcold:
	; ensure_loaded would seed FRAM even for reads and unchanged writes.
	; Read into unused CAT staging bytes, poisoned with invalid IDs. If
	; invalid, distinguish a stable bad record from an incomplete read.
	sub.l er5, er5
	bsr .Lcompare:16
	mov.l @cat_cmd_buffer+48:24, er5
	mov.l #cat_cmd_buffer+48, er3
	bsr .Lvalid:16
	bne .Lloaded
	bsr .Lcompare:16
	bne .Lfailed:16
	mov.l #0x4dca8400, er5        ; both panel defaults, never just one
	mov.l er5, @cat_cmd_buffer+48:24
.Lloaded:
	cmp.b #0xff, r4h
	beq .Lresult:16
	mov.b @er6, r0l
	cmp.b r4h, r0l
	beq .Lreturn:16
	mov.b r4h, @er6
	mov.l @cat_cmd_buffer+48:24, er5  ; independent expected triple
	jsr @fk_idle:24
	beq .Lbusy:16
	; Prime a cold cache in RAM only. save_dial's ensure_loaded now
	; skips the seed, so even a first change writes exactly one record.
	mov.w @im_ram_magic:24, r0
	cmp.w #0x1d1e, r0
	beq .Lsave
	mov.w @cat_cmd_buffer+48:24, r0
	mov.w r0, @im_ram_buf:24
	mov.b @cat_cmd_buffer+50:24, r0l
	mov.b r0l, @im_ram_buf+2:24
	mov.w #0x1d1e, r0
	mov.w r0, @im_ram_magic:24
.Lsave:
	mov.w r4, r1
	jsr @save_dial:24
	bsr .Lcompare:16
	bne .Luncertain
	bsr .Llive_matches:16
	bne .Luncertain
.Lresult:
	mov.b @er6, r0l
.Lreturn:
	rts
.Lbusy:
	mov.b #0xfe, r0l
	rts
.Luncertain:
	sub.w r0, r0                  ; reload on next use; no rollback claim
	mov.w r0, @im_ram_magic:24
.Lfailed:
	mov.b #0xff, r0l
	rts

.Llive_matches:
	mov.w @im_ram_magic:24, r0
	cmp.w #0x1d1e, r0
	bne .Lreturn
	mov.l @im_ram_buf:24, er0
	and.l #0xffffff00, er0
	cmp.l er5, er0
	rts

; Same whole-record policy as the panel. entry_is_valid preserves ER3.
.Lvalid:
	mov.b @er3+, r0l
	cmp.b #0x4d, r0l
	bne .Linvalid
	mov.b @er3+, r0l
	jsr @entry_is_valid:24
	beq .Lreturn
	mov.b @er3, r0l
	jmp @entry_is_valid:24
.Linvalid:
	sub.b r0l, r0l
	rts

; Z iff all three bytes match ER5. Invert each expected byte so a short
; transfer cannot verify against earlier contents of the staging slot.
.Lcompare:
	mov.l er5, er0
	not.l er0
	and.l #0xffffff00, er0
	mov.l #cat_cmd_buffer+48, er3
	mov.l er0, @er3
	mov.w #0x5804, r1
	mov.w #3, r2
	jsr @fram_read_block:24
	mov.l @cat_cmd_buffer+48:24, er0
	cmp.l er5, er0
	rts
