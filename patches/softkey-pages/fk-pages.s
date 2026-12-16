; FKP1, entered only by the shared idle-RX FK handler. R1L = absolute slot
; 0..5, R1H = Menu index, c0 + stock ID, or ff (read). Return the effective
; entry, a0 + ER2 pointing to a typed dynamic suffix, fe BUSY or ff SAVE.
; FK has saved ER4..6. Use only the unused tail of its counted CAT buffer.
	.h8300sx
	.text
	.align 2
	.global fk_pages_binding, fk_save_action, fk_identities
fk_pages_binding:
	mov.w r1, r4
	bra .Lload
; FKA1 only. Keep the policy-checked code separate from FKP1's FUNC tag.
fk_save_action:
	mov.w r1, e4
	mov.w r1, r4
	mov.b #0x9f, r4h
.Lload:
	jsr @skp_ensure_loaded:24
	mov.l #skp_ram_buf, er1
	jsr @buf_is_valid:24
	beq .Lfailed:16
	mov.b r4l, r0l
	jsr @slot_record:24
	mov.l er3, er5
	cmp.b #0xff, r4h
	beq .Leffective:16

	; Never trust a stale overlay or save into a different bank after a
	; failed panel save. The selected record and page selector must agree.
	bsr .Lcheck_record:16
	bne .Lfailed:16
	bsr .Lcheck_bank:16
	beq .Lmatched
	; Uninitialized or invalid FRAM: P1 live, P2 defaults. Confirm that
	; the read was complete before treating the mismatch as first use.
	mov.l #cat_cmd_buffer+48, er1
	jsr @buf_is_valid:24
	bne .Lfailed:16
	mov.l #cat_cmd_buffer+48, er1
	bsr .Lread_bank:16
	bne .Lfailed:16
	mov.b @skp_ram_buf+1:24, r0l
	bne .Lfailed:16
	mov.l @skp_ram_buf+4:24, er0
	and.l #0xffffff, er0
	cmp.l #0x0a0f03, er0
	bne .Lfailed:16
	mov.b #1, r6h                 ; initialize only on a changed inactive ID
	bra .Lpropose
.Lmatched:
	sub.b r6h, r6h
.Lpropose:
	bsr .Loverride:16
	mov.b r0l, r6l
	mov.b #0x4b, r0h              ; K
	cmp.b #0x9f, r4h
	bhi .Lfunction
	blo .Lreplace
	mov.w e4, r0
	mov.b r0h, r4h
	mov.b #0x4d, r0h              ; M
.Lreplace:
	mov.b r0h, r6h
	jsr @fk_idle:24
	beq .Lbusy:16
	cmp.b r4h, r6l
	beq .Leffective:16
	mov.b r6h, r0h
	mov.b r4l, r0l
	mov.w r0, @er5
	mov.b r4h, r0h
	mov.b r4h, r0l
	not.b r0l
	mov.w r0, @(2,er5)
	bsr .Lsave_record:16
	bne .Luncertain:16
	; Check the actual decoded code, not the shared a0 reply tag.
	bsr .Loverride:16
	cmp.b r4h, r0l
	bne .Luncertain:16
	bra .Loverlaid:16

.Lfunction:
	; Persist and verify the underlying ID *before* removing a Menu or
	; MODS override. An interrupted replacement must not expose the old ID.
	bsr .Lsource:16
	bne .Linactive
	mov.b @er1, r6h
	add.b #0xc0, r6h
	mov.b r0l, r1l
	mov.b r4h, r1h
	add.b #0x40, r1h
	jsr @fk_stock_binding:24
	cmp.b #42, r0l
	bhi .Lreturn:16              ; shared word save returned BUSY or SAVE
	bra .Lclear
.Linactive:
	mov.b @er1, r0l
	add.b #0xc0, r0l
	cmp.b r4h, r0l
	beq .Lsame
	jsr @fk_idle:24
	beq .Lbusy:16
	mov.b r4h, r0l
	add.b #0x40, r0l
	mov.b r0l, @er1
	mov.b r6h, r6h
	beq .Lone_id
	mov.l #skp_ram_buf+2, er2
	jsr @snapshot_live:24
	mov.w #0x5807, r1
	mov.w #8, r2
	mov.l #skp_ram_buf, er3
	bra .Lpersist
.Lone_id:
	mov.l er1, er3
	mov.b r4l, r1l
	extu.w r1
	add.w #0x5809, r1
	mov.w #1, r2
.Lpersist:
	jsr @fram_write_block:24
	bsr .Lcheck_bank:16
	bne .Luncertain:16
	mov.b #0xff, r6h
	bra .Lclear
.Lsame:
	mov.b r4h, r6h
.Lclear:
	cmp.b #0xff, r6l
	beq .Lverify
	jsr @fk_idle:24
	beq .Linterrupted
	mov.l #0xffffffff, er0
	mov.l er0, @er5
	bsr .Lsave_record:16
	bne .Luncertain
.Lverify:
	bsr .Leffective:16
	cmp.b r4h, r0l
	bne .Luncertain
	rts
.Linterrupted:
	; BUSY promises no mutation. If we already changed a hidden ID,
	; persistence is uncertain even though the old override still wins.
	cmp.b r4h, r6h
	beq .Lbusy
	bra .Lfailed
.Luncertain:
	sub.w r0, r0
	mov.w r0, @skp_ram_magic:24
.Lfailed:
	mov.b #0xff, r0l
	rts
.Lbusy:
	mov.b #0xfe, r0l
.Lreturn:
	rts

.Loverride:
	mov.b r4l, r0h
	mov.l er5, er3
	jmp @decode_record:24
.Leffective:
	bsr .Loverride:16
	cmp.b #0xff, r0l
	bne .Loverlaid
	bsr .Lsource:16
	mov.b @er1, r0l
	cmp.b #42, r0l
	bhi .Lfailed
	add.b #0xc0, r0l
	rts
.Loverlaid:
	cmp.b #0x9e, r0l
	bls .Lreturn
	; Permanent identities, not an installed/assignable list. An unknown
	; or damaged M record is inert on the panel, never its hidden FUNC.
	mov.l #fk_identities, er2
.Lfind:
	mov.b @er2+, r0h
	beq .Lfailed
	cmp.b r0h, r0l
	beq .Lfound
.Lskip:
	mov.b @er2+, r0h
	bne .Lskip
	bra .Lfind
.Lfound:
	mov.b #0xa0, r0l
	rts

; ER1 points at the authoritative ID. Z set for live (R0L local A/B/C),
; clear for the saved inactive slot. The active bank can lag panel edits.
.Lsource:
	mov.b r4l, r0l
	sub.b r0h, r0h
	cmp.b #3, r0l
	blo .Lpage
	add.b #-3, r0l
	inc.b r0h
.Lpage:
	mov.b @skp_ram_buf+1:24, r1l
	cmp.b r1l, r0h
	bne .Lsaved
	mov.b r0l, r1l
	extu.w r1
	extu.l er1
	add.l #soft_key_assignments, er1
	cmp.b r0l, r0l
	rts
.Lsaved:
	mov.b r4l, r1l
	extu.w r1
	extu.l er1
	add.l #skp_ram_buf+2, er1
	rts

.Lsave_record:
	mov.l er5, er3
	jsr @write_record:24
.Lcheck_record:
	mov.l er5, er1
	sub.l #skp_records, er1
	add.w #0x5b80, r1
	mov.w #4, r2
	mov.l #cat_cmd_buffer+56, er3
	mov.l @er5, er0
	not.l er0
	mov.l er0, @er3
	jsr @fram_read_block:24
	mov.l @cat_cmd_buffer+56:24, er0
	mov.l @er5, er1
	cmp.l er1, er0
	rts

; Z iff the whole block matches. Keep the expected bytes on the stack
; and poison the staging area with their inverse before every SPI read.
.Lcheck_bank:
	mov.l #skp_ram_buf, er1
.Lread_bank:
	mov.l #cat_cmd_buffer+48, er3
	mov.l @er1+, er0
	mov.l er0, @-er7
	not.l er0
	mov.l er0, @er3
	mov.l @er1, er0
	mov.l er0, @-er7
	not.l er0
	mov.l er0, @(4,er3)
	mov.w #0x5807, r1
	mov.w #8, r2
	jsr @fram_read_block:24
	mov.l @er7+, er0
	mov.l @er7+, er1
	mov.l @cat_cmd_buffer+52:24, er2
	cmp.l er2, er0
	bne .Ldone
	mov.l @cat_cmd_buffer+48:24, er2
	cmp.l er2, er1
.Ldone:
	rts

	.section .rodata
fk_identities:
	.byte 0xa0
	.asciz ",PAGE:MODS;"
	.byte 0xa1
	.asciz ",TOOL:QTUNE;"
	.byte 0xa2
	.asciz ",TOOL:SWEEP;"
	.byte 0xa3
	.asciz ",TOOL:PROFL;"
	.byte 0xa4
	.asciz ",TOOL:PLOT;"
	.byte 0
