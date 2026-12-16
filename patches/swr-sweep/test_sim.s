	.h8300sx
	.bss
	.align 2
	.global frozen_a
frozen_a: .space 16
	.global frozen_b
frozen_b: .space 16
	.global frozen_c
frozen_c: .space 12
	.global lease
lease: .space 4
	.global phase, ticks
phase: .space 1
ticks: .space 1
	.global abort_scan
abort_scan: .space 1
	.global dial
dial: .space 1
	.global txb_active
txb_active: .space 1
	.global fp_active
fp_active: .space 1
	.global fp_cursor
fp_cursor: .space 1
	.global tx_abi
tx_abi: .space 4
	.global popup
popup: .space 1
	.global key_flags
key_flags: .space 1
	.global held
held: .space 4
	.global encoder
encoder: .space 1
	.global link_flags
link_flags: .space 1
	.global retries
retries: .space 1
	.global trigger
trigger: .space 1
	.global panel_test
panel_test: .space 1
	.global special
special: .space 1
	.global lists
lists: .space 1
	.global cw_edit
cw_edit: .space 1
	.global scan_flags
scan_flags: .space 1
	.global scope_state
scope_state: .space 1
	.global memory
memory: .space 1
	.global split
split: .space 1
	.global mode
mode: .space 74
	.global vfo
vfo: .space 106
	.global motion
motion: .space 1
	.global synth
synth: .space 1
	.global rx_hz
rx_hz: .space 4
	.global tx_hz
tx_hz: .space 4
	.global seq
seq: .space 1
	.global phdr
phdr: .space 1
	.global wait_flags
wait_flags: .space 1
	.global swr_flags
swr_flags: .space 1
	.global atas
atas: .space 1
	.global tuner
tuner: .space 1
	.global mode_flags
mode_flags: .space 1
	.global mox
mox: .space 1
	.global cat_flags
cat_flags: .space 1
	.global spot
spot: .space 1
	.global temp
temp: .space 1
	.global quick
quick: .space 1
	.global forward
forward: .space 1
	.global reflected
reflected: .space 1
	.global power_group
power_group: .space 1
	.global scale_mid
scale_mid: .space 1
	.align 2
record: .space 64
provider_token: .space 4
provider_phase: .space 1
	.text
	.global build_frame, acquire, inspect, finish, confirm, swr_sample
	.global tx_call, mark_dirty, beep_error, _main
acquire:
	mov.b @provider_phase:24, r3l
	bne .Lno_lease
	cmp.l #4000, er2
	bne .Lno_lease
	mov.l @provider_token:24, er0
	add.l #0x100, er0
	mov.b #5, r0l
	mov.l er0, @provider_token:24
	mov.b #2, r3l
	mov.b r3l, @provider_phase:24
	rts
inspect:
	mov.l @provider_token:24, er3
	cmp.l er3, er0
	bne .Lno_lease
	mov.l #record, er1
	sub.l er0, er0
	mov.b @provider_phase:24, r0l
	rts
.Lno_lease:
	sub.l er0, er0
	rts
finish:
	mov.b #3, r3l
	mov.b r3l, @provider_phase:24
	rts
confirm:
	; The real provider is checked in dual-MCU tests. Here require the
	; consumer to have wiped its old record before confirming teardown.
	mov.l @record:24, er3
	bne .Lno_lease
	mov.l @record+60:24, er3
	bne .Lno_lease
	mov.b r3l, @provider_phase:24
	mov.l #1, er0
	rts
	.global load_rx, flush_vfo
load_rx:
	rts
flush_vfo:
	bclr #6, @motion:24
	rts
build_frame:
swr_sample:
tx_call:
mark_dirty:
beep_error:
	rts
_main:
	mov.l er7, er6
	mov.b #0x80, r0l
	mov.b r0l, @memory:24
	mov.b r0l, @link_flags:24
	mov.b r0l, @scale_mid:24
	mov.b #2, r0l
	mov.b r0l, @power_group:24
	mov.l #14200370, er0
	mov.l er0, @vfo:24
	mov.l er0, @rx_hz:24
	mov.l er0, @tx_hz:24
	mov.l #0x01000000, er0
	mov.l er0, @held:24
	; Legacy Quick Tune-only provider: RUN_RX must fail closed.
	mov.l #0x54010000, er0
	mov.l er0, @tx_abi:24
	mov.b #7, r0l
	jsr @_scan_tool:24
	mov.l @lease:24, er0
	bne .Lbad:16
	bset #6, @motion:24
	mov.l #0x54015301, er0
	mov.l er0, @tx_abi:24
	; Busy workspace: both starts return synchronously with no lease.
	mov.b #2, r0l
	mov.b r0l, @provider_phase:24
	mov.l #4, er0
	mov.l er0, @provider_token:24
	mov.b #7, r0l
	jsr @_scan_tool:24
	mov.b #4, r0l
	mov.b r0l, @held:24
	mov.b #8, r0l
	jsr @_scan_tool:24
	mov.b @phase:24, r0l
	bne .Lbad:16
	mov.l @lease:24, er0
	bne .Lbad:16
	mov.b r0l, @provider_phase:24
	mov.l er0, @provider_token:24
	mov.b #1, r0l
	mov.b r0l, @held:24
	mov.b #7, r0l
	jsr @_scan_tool:24
	mov.b @phase:24, r0l
	cmp.b #1, r0l
	bne .Lbad:16
	mov.w @record+44:24, r0
	cmp.w #14100, r0
	bne .Lbad:16
	mov.l @record+48:24, er0
	cmp.l #14200370, er0
	bne .Lbad:16
	; A tick while held does not move the frequency.
	mov.b #1, r0l
	jsr @_scan_event:24
	mov.l @vfo:24, er0
	cmp.l #14200370, er0
	bne .Lbad
	sub.l er0, er0
	mov.l er0, @held:24
	mov.b #1, r0l
	jsr @_scan_event:24
	mov.l @vfo:24, er0
	cmp.l #14100000, er0
	bne .Lbad:16
	; A completed repeat can rotate its token only once the pass is home.
	mov.l #14200370, er0
	mov.l er0, @vfo:24
	mov.l er0, @record+52:24
	mov.b #3, r0l
	mov.b r0l, @retries:24
	mov.b #10, r0l
	mov.b r0l, @phase:24
	mov.b #1, r0l
	mov.b r0l, @ticks:24
	mov.b r0l, @record+60:24
	mov.b #41, r0l
	mov.b r0l, @record+41:24
	mov.b #17, r0l
	mov.b r0l, @record:24
	mov.b r0l, @record+40:24
	mov.b #1, r0l
	jsr @_scan_event:24
	mov.b @phase:24, r0l
	cmp.b #11, r0l
	bne .Lbad
	mov.l @lease:24, er0
	cmp.l #0x205, er0
	bne .Lbad
	mov.b @record:24, r0l
	cmp.b #17, r0l
	bne .Lbad
	mov.w @record+40:24, r0
	cmp.w #0x1129, r0
	bne .Lbad
	mov.l @vfo:24, er0
	cmp.l #14200370, er0
	bne .Lbad
	mov.b #1, r0l
	jsr @_scan_event:24
	mov.b @phase:24, r0l
	cmp.b #2, r0l
	bne .Lbad
	mov.l @vfo:24, er0
	cmp.l #14100000, er0
	bne .Lbad
	cmp.l er6, er7
	bne .Lbad
	sub.l er0, er0
	rts
.Lbad:
	mov.l #1, er0
	rts
