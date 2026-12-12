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

int main(void) {
    test_first_boot_preserves_live_page0_and_toggles_to_page1();
    test_corrupt_fram_reseeds_cleanly();
    test_guards_and_non_clar_pass_through();
    test_f_preview_shows_target_page_inverted();
    test_current_page_only_uses_a_free_rx_badge();
    puts("softkey-pages host C tests: 5/5 passed");
    return 0;
}
