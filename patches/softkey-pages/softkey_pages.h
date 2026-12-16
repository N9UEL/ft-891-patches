/*
 * Behavioral model for patches/softkey-pages (FT-891 MAIN 01-10 soft-key paging).
 *
 * Original code (MIT). Keep this pure C99 model in lockstep with entry.s so
 * host C unit tests exhaustively verify 2-page [A]/[B]/[C] toggling on
 * [F]+[CLAR], stock F-LIST edit snapshotting, FRAM persistence, and guards.
 */

#ifndef FT891_SOFTKEY_PAGES_H
#define FT891_SOFTKEY_PAGES_H

#include <stdbool.h>
#include <stdint.h>

#define SKP_KEY_CLAR 4u
#define SKP_FLIST_MAX_ID 0x2au /* 42 */

#define SKP_RAM_MAGIC 0x5047u /* 'PG' */
#define SKP_FRAM_MAGIC 0x50u  /* 'P' */

/* Default Page 1 soft keys when FRAM is first initialized: WDH, DNR, MON */
#define SKP_DEFAULT_P1_A 10u /* WDH */
#define SKP_DEFAULT_P1_B 15u /* DNR */
#define SKP_DEFAULT_P1_C 3u  /* MON */

/* Fallback Page 0 defaults only if live RAM is somehow out of range (> 42) */
#define SKP_FALLBACK_P0_A 0u /* TNR */
#define SKP_FALLBACK_P0_B 1u /* VOX */
#define SKP_FALLBACK_P0_C 4u /* SPL */

#define SKP_SPECIAL_GUARD 0x80u
#define SKP_RADIO_NORMAL_GUARD 0x89u
#define SKP_POPUP_GUARD 0xf0u
#define SKP_CW_EDIT_GUARD 0x80u
#define SKP_CW_TEMP_FUNC_BIT 0x02u
#define SKP_LIST_GUARD 0x90u
#define SKP_KEY_SUPPRESS_BIT 0x01u

typedef struct {
    uint8_t wait_display_flags;
    uint8_t tuner_active_flags;
    uint8_t panel_special_mode_flags;
    uint8_t radio_mode_flags;
    uint8_t panel_popup_screen_flags;
    uint8_t cw_edit_and_list_flags;
    uint8_t panel_list_screen_flags;
    uint8_t key_event_flags;
    uint8_t soft_key_assignments[3]; /* live 0xff8cee..0xff8cf0 */
    uint16_t softkey_focus_timer;

    /* Scratch RAM (0xFF900c..0xFF9015) + FRAM (0x5807..0x580e) */
    uint16_t ram_magic;
    uint8_t ram_buf[8]; /* [0]='P', [1]=active_page (0|1), [2..4]=p0, [5..7]=p1 */
    uint8_t fram[8];

    /* Separate numbered-key and MODS overrides. No Menu ID in a stock function slot. */
    uint8_t records[6][4];
    uint8_t pending_slot;
    uint8_t pending_menu;
    uint8_t pending_ticks;
    bool prompt_shown;

    /* Observability */
    unsigned int fram_read_calls;
    unsigned int fram_write_calls;
    unsigned int save_16e_calls;
    unsigned int save_170_calls;
    unsigned int beep_confirm_calls;
} SoftkeyPagesState;

static inline bool skp_buf_is_valid(const uint8_t buf[8]) {
    if (buf[0] != SKP_FRAM_MAGIC || buf[1] > 1u) {
        return false;
    }
    for (int i = 2; i < 8; i++) {
        if (buf[i] > SKP_FLIST_MAX_ID) {
            return false;
        }
    }
    return true;
}

static inline uint8_t skp_sanitize_func(uint8_t val, uint8_t fallback) {
    return (val <= SKP_FLIST_MAX_ID) ? val : fallback;
}

static inline void skp_ensure_loaded(SoftkeyPagesState *s) {
    if (s->ram_magic == SKP_RAM_MAGIC) {
        return;
    }
    s->fram_read_calls++;
    for (int i = 0; i < 8; i++) {
        s->ram_buf[i] = s->fram[i];
    }
    if (!skp_buf_is_valid(s->ram_buf)) {
        s->ram_buf[0] = SKP_FRAM_MAGIC;
        s->ram_buf[1] = 0u; /* start on Page 0 (user's existing live keys) */
        s->ram_buf[2] = skp_sanitize_func(s->soft_key_assignments[0], SKP_FALLBACK_P0_A);
        s->ram_buf[3] = skp_sanitize_func(s->soft_key_assignments[1], SKP_FALLBACK_P0_B);
        s->ram_buf[4] = skp_sanitize_func(s->soft_key_assignments[2], SKP_FALLBACK_P0_C);
        s->ram_buf[5] = SKP_DEFAULT_P1_A;
        s->ram_buf[6] = SKP_DEFAULT_P1_B;
        s->ram_buf[7] = SKP_DEFAULT_P1_C;
    }
    s->ram_magic = SKP_RAM_MAGIC;
}

static inline uint8_t skp_slot_override(const SoftkeyPagesState *s, unsigned int n) {
    if (n >= 6u) return 0xffu;
    const uint8_t *r = s->records[n];
    if (r[0] == 'M') {
        if (r[1] != n || r[2] < 0xa0u || r[2] == 0xffu || (r[2] ^ r[3]) != 0xffu)
            return 0x9fu; /* inert, not a stock fallback */
        return r[2];
    }
    if (r[0] != 'K' || r[1] != n || r[2] > 158u || (r[2] ^ r[3]) != 0xffu)
        return 0xffu;
    return r[2];
}

/* Panel input is a local ABC slot, FK names an absolute slot. */
static inline uint8_t skp_override(const SoftkeyPagesState *s, unsigned int key) {
    if (key >= 3u || s->ram_buf[1] > 1u) return 0xffu;
    return skp_slot_override(s, s->ram_buf[1] * 3u + key);
}

/* FKP1 excludes the picker. Dynamic IDs are readable, never writable. */
static inline uint8_t skp_fk_read(const SoftkeyPagesState *s, unsigned int slot) {
    if (slot >= 6u || !skp_buf_is_valid(s->ram_buf)) return 0xffu;
    uint8_t entry = skp_slot_override(s, slot);
    if (entry != 0xffu)
        return entry == 0x9fu || entry > 0xa4u ? 0xffu : entry;
    uint8_t id = slot / 3u == s->ram_buf[1] ? s->soft_key_assignments[slot % 3u]
                                           : s->ram_buf[slot + 2u];
    return id <= SKP_FLIST_MAX_ID ? (uint8_t)(0xc0u + id) : 0xffu;
}

static inline bool skp_browse_tap(SoftkeyPagesState *s, unsigned int key, uint8_t menu) {
    if (key >= 3u || menu > 158u || s->ram_buf[1] > 1u ||
        (s->radio_mode_flags & 0x8du) != 8u || (s->wait_display_flags & 0x80u)) {
        s->pending_ticks = 0;
        return false;
    }
    uint8_t n = (uint8_t)(s->ram_buf[1] * 3u + key);
    if (s->pending_slot != n || s->pending_menu != menu || !s->prompt_shown ||
        !s->pending_ticks || s->pending_ticks > 225u) {
        s->pending_slot = n;
        s->pending_menu = menu;
        s->prompt_shown = false;
        s->pending_ticks = 250u;
        return false;
    }
    uint8_t *r = s->records[n];
    r[0] = 'K';
    r[1] = n;
    r[2] = menu;
    r[3] = (uint8_t)~menu;
    s->fram_write_calls++;
    s->pending_ticks = 0;
    return true;
}

static inline bool skp_f_chord(SoftkeyPagesState *s, uint8_t second_key) {
    if (second_key != SKP_KEY_CLAR) {
        return false;
    }
    if ((s->wait_display_flags & 0x80u) != 0u ||
        (s->panel_special_mode_flags & SKP_SPECIAL_GUARD) != 0u ||
        (s->radio_mode_flags & SKP_RADIO_NORMAL_GUARD) != 0u ||
        (s->cw_edit_and_list_flags & SKP_CW_EDIT_GUARD) != 0u ||
        (s->panel_list_screen_flags & SKP_LIST_GUARD) != 0u ||
        (s->panel_popup_screen_flags & SKP_POPUP_GUARD) != 0u) {
        return false;
    }

    skp_ensure_loaded(s);

    /* Snapshot live [A]/[B]/[C] into the currently active page so any stock
     * F-LIST reassignments made on this page are preserved. */
    uint8_t cur_page = s->ram_buf[1];
    int cur_off = (cur_page == 0u) ? 2 : 5;
    for (int i = 0; i < 3; i++) {
        if (s->soft_key_assignments[i] <= SKP_FLIST_MAX_ID) {
            s->ram_buf[cur_off + i] = s->soft_key_assignments[i];
        }
    }

    /* Toggle page and load its [A]/[B]/[C] into live RAM. */
    uint8_t next_page = (uint8_t)(cur_page ^ 1u);
    s->ram_buf[0] = SKP_FRAM_MAGIC;
    s->ram_buf[1] = next_page;
    int next_off = (next_page == 0u) ? 2 : 5;
    for (int i = 0; i < 3; i++) {
        s->soft_key_assignments[i] = s->ram_buf[next_off + i];
    }

    /* Persist our 8-byte bank and stock FRAM slots (0x16e, 0x170). */
    s->fram_write_calls++;
    for (int i = 0; i < 8; i++) {
        s->fram[i] = s->ram_buf[i];
    }
    s->save_16e_calls++;
    s->save_170_calls++;

    /* Clear any stale focus/toast and suppress [F] release. */
    s->panel_popup_screen_flags &= (uint8_t)~0x08u;
    s->softkey_focus_timer = 0u;
    s->cw_edit_and_list_flags =
        (uint8_t)(s->cw_edit_and_list_flags & (uint8_t)~SKP_CW_TEMP_FUNC_BIT);
    s->key_event_flags = (uint8_t)(s->key_event_flags | SKP_KEY_SUPPRESS_BIT);
    s->beep_confirm_calls++;
    return true;
}

/* Called after stock has populated the five left-side status slots. */
static inline void skp_current_page(SoftkeyPagesState *s, uint8_t opcode, uint8_t *payload) {
    if (opcode != 0x20u || (s->tuner_active_flags & 2u) || (s->wait_display_flags & 0x80u)) {
        return;
    }
    for (int off = 72; off >= 56; off -= 4) {
        if (!(payload[off] & 0x80u)) {
            skp_ensure_loaded(s);
            payload[off] = 0xa0u; /* visible, two centered characters */
            payload[off + 1] = 'P';
            payload[off + 2] = (uint8_t)('1' + s->ram_buf[1]);
            payload[off + 3] = ' ';
            return;
        }
    }
}

static inline void skp_f_preview(SoftkeyPagesState *s, uint8_t *payload) {
    skp_ensure_loaded(s);
    payload[118] = 0x83u; /* 3 chars, inverted */
    payload[119] = 'P';
    payload[120] = 'G';
    payload[121] = (s->ram_buf[1] == 0u) ? '2' : '1';
    payload[122] = ' ';
    payload[123] = ' ';
}

#endif
