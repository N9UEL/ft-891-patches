; MAIN 01-10 stock global F-LIST assignments, not the current page or mode.
	.h8300sx
	.text
	.align 2
	.global fk_keys_available, fk_keys_binding

; Z set for a global layout. Soft-key pages owns F+CLAR even on P1;
; 891flash modekeys redirects the main loop's mode-task call on every mode.
; Check installed code, not the current labels, VS or stale FRAM records.
fk_keys_available:
	mov.l @key_bus_f_clar:24, er0
	cmp.l #0xffffffff, er0
	bne .Llayout
	mov.l @mode_task_call:24, er0
	and.l #0xffffff, er0
	cmp.l #mode_task, er0
.Llayout:
	rts

; R1L = slot, R1H = raw stock ID or ff (read). Return live ID, fe (BUSY)
; or ff (SAVE). FK has saved er4..er6 and no longer needs the parse state.
fk_keys_binding:
	mov.b r1l, r4l
	extu.w r4
	extu.l er4
	add.l #soft_key_assignments, er4
	mov.b @er4, r0l
	cmp.b #42, r0l
	bhi .Lfailed
	cmp.b #0xff, r1h
	beq .Lreturn
	cmp.b r1h, r0l
	beq .Lreturn
	mov.b r0l, r6l
	mov.b r1h, r6h
	mov.l er4, er5
	bclr #0, r5l                 ; A/B or C/F-LIST page
	bsr .Lcheck_pair:16           ; don't overwrite an out-of-sync neighbor
	bne .Lfailed
	jsr @fk_idle:24
	beq .Lbusy
	mov.b r6h, @er4
	cmp.l #soft_key_assignments, er5
	bne .Lsave_c
	jsr @fram_save_setting_16e:24
	bra .Lverify
.Lsave_c:
	jsr @fram_save_setting_170:24
.Lverify:
	bsr .Lcheck_pair:16
	bne .Lrestore
	mov.b @er4, r0l
	cmp.b r6h, r0l
	beq .Lreturn
.Lrestore:
	mov.b r6l, @er4               ; don't leave a failed edit live
.Lfailed:
	mov.b #0xff, r0l
	rts
.Lbusy:
	mov.b #0xfe, r0l
.Lreturn:
	rts

; Compare both bytes of the stock save unit. Poison the staging bytes
; first so a partial SPI read cannot reuse a previous successful result.
.Lcheck_pair:
	mov.w #0x16e, r1
	cmp.l #soft_key_assignments, er5
	beq .Lread
	adds #2, er1
.Lread:
	mov.w #2, r2
	mov.l #cat_cmd_buffer+48, er3
	mov.w @er5, r0
	not.w r0
	mov.w r0, @er3
	jsr @fram_read_block:24
	mov.w @cat_cmd_buffer+48:24, r0
	mov.w @er5, r1
	cmp.w r1, r0
	rts
