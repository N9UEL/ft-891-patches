/*
 * Host C99 unit tests for patches/softkey-pages.
 */

#include <assert.h>
#include <stdio.h>
#include <string.h>

#include "softkey_pages.h"

static SoftkeyPagesState make_state(void) {
    SoftkeyPagesState s;
    memset(&s, 0, sizeof(s));
    memset(s.fram, 0xff, sizeof(s.fram)); /* uninitialized FRAM */
    s.soft_key_assignments[0] = 4u;       /* SPL */
    s.soft_key_assignments[1] = 7u;       /* NAR */
    s.soft_key_assignments[2] = 0u;       /* TNR */
    s.softkey_focus_timer = 150u;
    s.cw_edit_and_list_flags = SKP_CW_TEMP_FUNC_BIT;
    return s;
}

static void test_first_boot_preserves_live_page0_and_toggles_to_page1(void) {
    SoftkeyPagesState s = make_state();

    /* First [F]+[CLAR] snapshots live keys into Page 0 and activates Page 1 */
    assert(skp_f_chord(&s, SKP_KEY_CLAR));
    assert(s.fram_read_calls == 1u);
    assert(s.fram_write_calls == 1u);
    assert(s.save_16e_calls == 1u);
    assert(s.save_170_calls == 1u);
    assert(s.beep_confirm_calls == 1u);
    assert(s.softkey_focus_timer == 0u);
    assert((s.cw_edit_and_list_flags & SKP_CW_TEMP_FUNC_BIT) == 0u);
    assert((s.key_event_flags & SKP_KEY_SUPPRESS_BIT) != 0u);

    /* Live keys now hold Page 1 defaults (WDH, DNR, MON) */
    assert(s.soft_key_assignments[0] == SKP_DEFAULT_P1_A);
    assert(s.soft_key_assignments[1] == SKP_DEFAULT_P1_B);
    assert(s.soft_key_assignments[2] == SKP_DEFAULT_P1_C);

    /* FRAM captured original live keys in Page 0 and active_page = 1 */
    assert(s.fram[0] == SKP_FRAM_MAGIC);
    assert(s.fram[1] == 1u);
    assert(s.fram[2] == 4u && s.fram[3] == 7u && s.fram[4] == 0u);

    /* Edit Page 1 via stock F-LIST (e.g., change [B] to 30 = SPD) and flip back */
    s.soft_key_assignments[1] = 30u;
    assert(skp_f_chord(&s, SKP_KEY_CLAR));
    assert(s.fram_read_calls == 1u); /* RAM cache hit */
    assert(s.fram_write_calls == 2u);
    assert(s.fram[1] == 0u);
    assert(s.fram[6] == 30u); /* Page 1 edit persisted */
    assert(s.soft_key_assignments[0] == 4u);
    assert(s.soft_key_assignments[1] == 7u);
    assert(s.soft_key_assignments[2] == 0u);

    /* Cold reboot while on Page 0, edit [A] to 31 (ZIN), then toggle to Page 1 */
    s.ram_magic = 0u;
    s.soft_key_assignments[0] = 31u;
    assert(skp_f_chord(&s, SKP_KEY_CLAR));
    assert(s.fram_read_calls == 2u);
    assert(s.fram[1] == 1u);
    assert(s.fram[2] == 31u);
    assert(s.soft_key_assignments[0] == SKP_DEFAULT_P1_A);
    assert(s.soft_key_assignments[1] == 30u);
    assert(s.soft_key_assignments[2] == SKP_DEFAULT_P1_C);
}

static void test_corrupt_fram_reseeds_cleanly(void) {
    SoftkeyPagesState s = make_state();
    s.fram[0] = SKP_FRAM_MAGIC;
    s.fram[1] = 2u; /* invalid page index */
    for (int i = 2; i < 8; i++) {
        s.fram[i] = 1u;
    }
    assert(skp_f_chord(&s, SKP_KEY_CLAR));
    assert(s.fram[1] == 1u);
    assert(s.fram[2] == 4u && s.fram[3] == 7u && s.fram[4] == 0u);

    /* Out-of-range function byte (43) in FRAM forces re-seed */
    s.ram_magic = 0u;
    s.fram[7] = 43u;
    s.soft_key_assignments[0] = 2u;
    s.soft_key_assignments[1] = 8u;
    s.soft_key_assignments[2] = 9u;
    assert(skp_f_chord(&s, SKP_KEY_CLAR));
    assert(s.fram[2] == 2u && s.fram[3] == 8u && s.fram[4] == 9u);
    assert(s.soft_key_assignments[2] == SKP_DEFAULT_P1_C);
}

static void test_guards_and_non_clar_pass_through(void) {
    SoftkeyPagesState s = make_state();
    assert(!skp_f_chord(&s, 2u)); /* [A], not [CLAR] */

    s.wait_display_flags = 0x80;
    assert(!skp_f_chord(&s, SKP_KEY_CLAR));
    assert(!s.fram_write_calls && !s.save_16e_calls && !s.save_170_calls);

    const uint8_t popups[] = {0x80u, 0x40u, 0x20u, 0x10u};
    for (size_t i = 0; i < sizeof(popups); i++) {
        s = make_state();
        s.panel_popup_screen_flags = popups[i];
        assert(!skp_f_chord(&s, SKP_KEY_CLAR));
    }

    s = make_state();
    s.radio_mode_flags = 0x08u; /* menu */
    assert(!skp_f_chord(&s, SKP_KEY_CLAR));

    s = make_state();
    s.radio_mode_flags = 0x80u; /* alignment */
    assert(!skp_f_chord(&s, SKP_KEY_CLAR));

    s = make_state();
    s.panel_special_mode_flags = 0x80u;
    assert(!skp_f_chord(&s, SKP_KEY_CLAR));

    s = make_state();
    s.cw_edit_and_list_flags = 0x80u;
    assert(!skp_f_chord(&s, SKP_KEY_CLAR));

    s = make_state();
    s.panel_list_screen_flags = 0x80u;
    assert(!skp_f_chord(&s, SKP_KEY_CLAR));
}

static void test_f_preview_shows_target_page_inverted(void) {
    SoftkeyPagesState s = make_state();
    uint8_t payload[128];
    memset(payload, 0, sizeof(payload));

    /* On Page 0 -> preview shows inverted "PG2" in op_softkey_3 */
    skp_f_preview(&s, payload);
    assert(payload[118] == 0x83u);
    assert(payload[119] == 'P' && payload[120] == 'G' && payload[121] == '2');

    /* Flip to Page 1 -> preview shows inverted "PG1" */
    assert(skp_f_chord(&s, SKP_KEY_CLAR));
    skp_f_preview(&s, payload);
    assert(payload[118] == 0x83u);
    assert(payload[119] == 'P' && payload[120] == 'G' && payload[121] == '1');
}

static void test_current_page_only_uses_a_free_rx_badge(void) {
    for (unsigned mask = 0; mask < 32; mask++) {
        SoftkeyPagesState s = make_state();
        uint8_t payload[182], expected[182];
        memset(payload, 0x55, sizeof(payload));
        int last_free = -1;
        for (int slot = 0; slot < 5; slot++) {
            int off = 56 + 4 * slot;
            if (mask & (1u << slot)) {
                payload[off] |= 0x80u;
            } else {
                last_free = off;
            }
        }
        memcpy(expected, payload, sizeof(payload));
        skp_current_page(&s, 0x43u, payload); /* F-LIST */
        s.wait_display_flags = 0x80u;
        skp_current_page(&s, 0x20u, payload); /* TX */
        s.wait_display_flags = 0u;
        s.tuner_active_flags = 2u;
        skp_current_page(&s, 0x20u, payload); /* scope */
        assert(!s.fram_read_calls && !memcmp(payload, expected, sizeof(payload)));

        s.tuner_active_flags = 0u;
        skp_current_page(&s, 0x20u, payload);
        if (last_free >= 0) {
            memcpy(&expected[last_free], "\xa0P1 ", 4);
        }
        assert(!memcmp(payload, expected, sizeof(payload)));
        assert(!s.fram_write_calls && !s.save_16e_calls && !s.save_170_calls);
    }
}

static void test_confirmed_menu_records(void) {
    SoftkeyPagesState s = make_state();
    skp_ensure_loaded(&s);
    s.radio_mode_flags = 8u;
    for (unsigned int slot = 0; slot < 6; ++slot) {
        s.ram_buf[1] = (uint8_t)(slot / 3u);
        unsigned int key = slot % 3u;
        for (unsigned int menu = 0; menu <= 158; ++menu) {
            unsigned int writes = s.fram_write_calls;
            assert(!skp_browse_tap(&s, key, (uint8_t)menu));
            assert(s.fram_write_calls == writes);
            s.prompt_shown = true;
            s.pending_ticks = 200;
            assert(skp_browse_tap(&s, key, (uint8_t)menu));
            assert(skp_override(&s, key) == menu);
            assert(s.fram_write_calls == writes + 1);
            for (unsigned int i = 0; i < 4; ++i) {
                s.records[slot][i] ^= 1u;
                assert(skp_override(&s, key) == 0xffu);
                s.records[slot][i] ^= 1u;
            }
        }
    }
    assert(!memcmp(s.soft_key_assignments, "\x04\x07\x00", 3));
    assert(!s.save_16e_calls && !s.save_170_calls);
}

static void test_mod_records(void) {
    SoftkeyPagesState s = make_state();
    skp_ensure_loaded(&s);
    for (unsigned slot = 0; slot < 6; ++slot) {
        s.ram_buf[1] = (uint8_t)(slot / 3u);
        unsigned key = slot % 3u;
        uint8_t *r = s.records[slot];
        r[0] = 'M';
        for (unsigned code = 0; code <= 255; ++code) {
            r[2] = (uint8_t)code;
            r[3] = (uint8_t)~code;
            for (unsigned dest = 0; dest < 6; ++dest) {
                r[1] = (uint8_t)dest;
                int valid = slot == dest && code >= 0xa0 && code < 0xff;
                assert(skp_override(&s, key) == (valid ? code : 0x9fu));
                r[3] ^= 1u;
                assert(skp_override(&s, key) == 0x9fu);
                r[3] ^= 1u;
            }
        }
    }
    assert(!s.fram_write_calls);
}

static void test_fk_absolute_slots(void) {
    SoftkeyPagesState s = make_state();
    skp_ensure_loaded(&s);
    for (unsigned page = 0; page < 2; ++page) {
        s.ram_buf[1] = (uint8_t)page;
        for (unsigned slot = 0; slot < 6; ++slot) {
            s.ram_buf[slot + 2] = (uint8_t)(slot + 20);
            uint8_t *r = s.records[slot];
            r[1] = (uint8_t)slot;
            for (unsigned id = 0; id <= 255; ++id) {
                r[0] = 0xff;
                s.soft_key_assignments[slot % 3] = (uint8_t)id;
                unsigned source = slot / 3 == page ? id : slot + 20;
                assert(skp_fk_read(&s, slot) == (source <= 42 ? 0xc0 + source : 0xff));
                r[0] = 'M';
                r[2] = (uint8_t)id;
                r[3] = (uint8_t)~id;
                assert(skp_fk_read(&s, slot) == (id >= 0xa0 && id <= 0xa4 ? id : 0xff));
                r[3] ^= 1;
                assert(skp_fk_read(&s, slot) == 0xff);
                r[0] = 'K';
                r[3] ^= 1;
                if (id <= 158) assert(skp_fk_read(&s, slot) == id);
            }
            assert(s.ram_buf[1] == page);
        }
    }
    assert(skp_fk_read(&s, 6) == 0xff);
    assert(!s.fram_write_calls && !s.save_16e_calls && !s.save_170_calls);
}

static void test_prompt_guards(void) {
    SoftkeyPagesState s = make_state();
    skp_ensure_loaded(&s);
    s.radio_mode_flags = 8u;
    assert(!skp_browse_tap(&s, 0, 0x86));
    for (int test = 0; test < 8; ++test) {
        SoftkeyPagesState v = s;
        v.prompt_shown = true;
        v.pending_ticks = 200;
        switch (test) {
        case 0: v.pending_ticks = 0; break;
        case 1: v.pending_ticks = 226; break;
        case 2: v.prompt_shown = false; break;
        case 3: v.ram_buf[1] = 1; break;
        case 4: v.pending_menu++; break;
        case 5: v.pending_slot++; break;
        case 6: v.radio_mode_flags |= 4; break;
        case 7: v.wait_display_flags = 0x80; break;
        }
        assert(!skp_browse_tap(&v, 0, 0x86));
        assert(!v.fram_write_calls && skp_override(&v, 0) == 0xffu);
    }
}

int main(void) {
    test_first_boot_preserves_live_page0_and_toggles_to_page1();
    test_corrupt_fram_reseeds_cleanly();
    test_guards_and_non_clar_pass_through();
    test_f_preview_shows_target_page_inverted();
    test_current_page_only_uses_a_free_rx_badge();
    test_confirmed_menu_records();
    test_prompt_guards();
    test_mod_records();
    test_fk_absolute_slots();
    puts("softkey-pages host C tests: 9/9 passed");
    return 0;
}
