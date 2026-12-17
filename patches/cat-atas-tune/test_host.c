/*
 * Host C99 unit tests for patches/cat-atas-tune (MAIN 01-10).
 */

#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "cat_atas_tune.h"

static CatAcInput idle_atas(uint8_t len, char p2, char p3) {
    CatAcInput in = {0};
    in.tuner_select = CAT_TUNER_ATAS;
    in.param_len = len;
    in.p2 = (uint8_t)p2;
    in.p3 = (uint8_t)p3;
    return in;
}

static void test_other_selections_are_stock(void) {
    static const char p2s[] = {'0', '1', '2'};
    for (unsigned sel = 0u; sel < 8u; ++sel) {
        if (sel == CAT_TUNER_ATAS) {
            continue;
        }
        for (unsigned len = 0u; len < 6u; ++len) {
            for (unsigned i = 0u; i < sizeof p2s; ++i) {
                for (char p3 = '0'; p3 <= '9'; ++p3) {
                    CatAcInput in = idle_atas((uint8_t)len, p2s[i], p3);
                    in.tuner_select = (uint8_t)(0xf8u | sel); /* upper bits ignored */
                    in.atas_flags = CAT_ATAS_BUSY | CAT_ATAS_REQUEST;
                    assert(cat_atas_ac(&in) == CAT_AC_STOCK);
                }
            }
        }
    }
}

static void test_atas_selection_ignores_upper_menu_bits(void) {
    CatAcInput in = idle_atas(3u, '2', '3');
    in.tuner_select = 0xf0u | CAT_TUNER_ATAS;
    assert(cat_atas_ac(&in) == CAT_AC_START);
}

static void test_starts_on_idle_receive(void) {
    static const char starts[][2] = {{'2', '3'}, {'0', '2'}, {'1', '2'}, {'9', '2'}};
    for (unsigned i = 0u; i < sizeof starts / sizeof starts[0]; ++i) {
        CatAcInput in = idle_atas(3u, starts[i][0], starts[i][1]);
        assert(cat_atas_ac(&in) == CAT_AC_START);
    }
}

static void test_start_is_idempotent_while_requested_or_tuning(void) {
    CatAcInput in = idle_atas(3u, '2', '3');
    in.atas_flags = CAT_ATAS_REQUEST;
    assert(cat_atas_ac(&in) == CAT_AC_OK);
    in.atas_flags = CAT_ATAS_BUSY;
    in.atas_seq_state = 4u;
    in.tx_rx_state = 3u;
    assert(cat_atas_ac(&in) == CAT_AC_OK);
}

static void test_start_refusals(void) {
    CatAcInput in = idle_atas(3u, '0', '2');
    in.manual_flags = CAT_ATAS_MANUAL;
    in.atas_flags = CAT_ATAS_BUSY; /* a jog also sets busy */
    assert(cat_atas_ac(&in) == CAT_AC_ERROR);

    in = idle_atas(3u, '2', '3');
    in.atas_seq_state = 8u; /* cooldown after an abort */
    assert(cat_atas_ac(&in) == CAT_AC_ERROR);

    in = idle_atas(3u, '2', '3');
    in.mode_flags = CAT_ALIGNMENT;
    assert(cat_atas_ac(&in) == CAT_AC_ERROR);

    for (uint8_t state = 1u; state < 12u; ++state) {
        in = idle_atas(3u, '2', '3');
        in.tx_rx_state = state;
        assert(cat_atas_ac(&in) == CAT_AC_ERROR);
    }

    in = idle_atas(3u, '2', '3');
    in.mode_flags = (uint8_t)~CAT_ALIGNMENT; /* other mode bits don't matter */
    assert(cat_atas_ac(&in) == CAT_AC_START);
}

static void test_stop(void) {
    CatAcInput in = idle_atas(3u, '2', '0');
    in.atas_flags = CAT_ATAS_BUSY;
    assert(cat_atas_ac(&in) == CAT_AC_ABORT);
    in.p2 = '0';
    assert(cat_atas_ac(&in) == CAT_AC_ABORT);

    in.atas_flags = CAT_ATAS_REQUEST;
    assert(cat_atas_ac(&in) == CAT_AC_CANCEL);
    in.atas_flags = 0u;
    assert(cat_atas_ac(&in) == CAT_AC_CANCEL);
    in.tx_rx_state = 3u; /* stop never needs idle receive */
    in.atas_seq_state = 8u;
    assert(cat_atas_ac(&in) == CAT_AC_CANCEL);

    in.manual_flags = CAT_ATAS_MANUAL;
    in.atas_flags = CAT_ATAS_BUSY;
    assert(cat_atas_ac(&in) == CAT_AC_ERROR);
}

static void test_jog_and_unknown_atas_values(void) {
    for (char p3 = '1'; p3 <= '9'; ++p3) {
        if (p3 == '3') {
            continue;
        }
        CatAcInput in = idle_atas(3u, '2', p3);
        assert(cat_atas_ac(&in) == CAT_AC_ERROR);
    }
}

static void test_plain_values_fall_back_to_stock(void) {
    static const char plain[] = {'1', '3', '4', '9', 'A'};
    for (unsigned i = 0u; i < sizeof plain; ++i) {
        CatAcInput in = idle_atas(3u, '0', plain[i]);
        assert(cat_atas_ac(&in) == CAT_AC_STOCK);
    }
    for (unsigned len = 1u; len < 8u; ++len) {
        if (len == 3u) {
            continue;
        }
        CatAcInput in = idle_atas((uint8_t)len, '2', '3');
        assert(cat_atas_ac(&in) == CAT_AC_STOCK);
    }
}

static void test_read_answer(void) {
    CatAcInput in = idle_atas(0u, 0, 0);
    assert(cat_atas_ac(&in) == CAT_AC_ANSWER);
    assert(cat_atas_answer_p3(&in) == '0');
    in.atas_flags = CAT_ATAS_REQUEST;
    assert(cat_atas_answer_p3(&in) == '3');
    in.atas_flags = CAT_ATAS_BUSY;
    assert(cat_atas_answer_p3(&in) == '3');
    in.atas_flags = (uint8_t)~(CAT_ATAS_REQUEST | CAT_ATAS_BUSY);
    assert(cat_atas_answer_p3(&in) == '0');
    in.atas_flags = CAT_ATAS_BUSY;
    in.manual_flags = CAT_ATAS_MANUAL;
    assert(cat_atas_answer_p3(&in) == '0');
}

/*
 * Exhaustive vectors for the H8 harness. test_sim.s walks every combination
 * of the values below (first dimension slowest), runs entry.s on each one
 * and hashes what it changed. One FNV-1a hash per (selection, length, P2,
 * P3) block is checked against VEC_HASH in test_vectors.s, which this
 * program generates from the C model. A normal run fails if that file is
 * stale; regenerate it with:
 *
 *   cc -std=c99 -Ipatches/cat-atas-tune patches/cat-atas-tune/test_host.c \
 *     -o /tmp/cat_atas_host && /tmp/cat_atas_host --emit \
 *     > patches/cat-atas-tune/test_vectors.s
 */
static const uint8_t VEC_SEL[] = {0x00, 0x01, 0x02, 0x03, 0x07, 0x0a, 0xfa, 0xff};
static const uint8_t VEC_LEN[] = {0, 1, 2, 3, 4};
static const uint8_t VEC_P2[] = {'0', '1', '2', '3', '9'};
static const uint8_t VEC_P3[] = {'0', '1', '2', '3', '4'};
static const uint8_t VEC_FLAGS[] = {0x00, 0x80, 0x20, 0xa0, 0x10, 0x41, 0x5f, 0xdf, 0xff};
static const uint8_t VEC_MANUAL[] = {0x00, 0x80, 0x7f};
static const uint8_t VEC_SEQ[] = {0, 1, 8};
static const uint8_t VEC_MODE[] = {0x00, 0x80, 0x7f};
static const uint8_t VEC_TXRX[] = {0, 1, 3};

#define VEC_N(a) (sizeof(a) / sizeof((a)[0]))
#define VEC_BLOCKS (VEC_N(VEC_SEL) * VEC_N(VEC_LEN) * VEC_N(VEC_P2) * VEC_N(VEC_P3))
#define FNV_BASIS 0x811c9dc5u
#define FNV_PRIME 16777619u

static uint32_t fnv(uint32_t h, uint8_t b) {
    return (h ^ b) * FNV_PRIME;
}

/* Hash the bytes the harness reads back, in its order: marker, seen, the
 * five state bytes, then cat_cmd_buffer+2..+5. Stub effects match test_sim.s. */
static uint32_t hash_outcome(uint32_t h, const CatAcInput *in) {
    uint8_t marker = 0u, seen = 0xeeu;
    uint8_t flags = in->atas_flags, seq = in->atas_seq_state;
    uint8_t buf[4] = {'0', in->p2, in->p3, 0xeeu}; /* +5 is stale */
    switch (cat_atas_ac(in)) {
    case CAT_AC_STOCK:
        marker = 1u;
        seen = in->param_len;
        break;
    case CAT_AC_ERROR:
        marker = 2u;
        break;
    case CAT_AC_OK:
        break;
    case CAT_AC_START:
        marker = 4u;
        flags |= CAT_ATAS_REQUEST;
        break;
    case CAT_AC_ABORT:
        marker = 5u;
        flags &= (uint8_t)~CAT_ATAS_BUSY;
        seq = 8u;
        break;
    case CAT_AC_CANCEL:
        flags &= (uint8_t)~CAT_ATAS_REQUEST;
        break;
    case CAT_AC_ANSWER:
        marker = 3u;
        seen = 6u;
        buf[1] = '2';
        buf[2] = cat_atas_answer_p3(in);
        buf[3] = ';';
        break;
    }
    const uint8_t out[] = {marker, seen, flags, in->manual_flags, seq,
                           in->mode_flags, in->tx_rx_state,
                           buf[0], buf[1], buf[2], buf[3]};
    for (unsigned i = 0u; i < sizeof out; ++i) {
        h = fnv(h, out[i]);
    }
    return h;
}

static void vector_hashes(uint32_t out[VEC_BLOCKS]) {
    unsigned block = 0u;
    for (unsigned a = 0u; a < VEC_N(VEC_SEL); ++a)
    for (unsigned b = 0u; b < VEC_N(VEC_LEN); ++b)
    for (unsigned c = 0u; c < VEC_N(VEC_P2); ++c)
    for (unsigned d = 0u; d < VEC_N(VEC_P3); ++d) {
        uint32_t h = FNV_BASIS;
        CatAcInput in = {0};
        in.tuner_select = VEC_SEL[a];
        in.param_len = VEC_LEN[b];
        in.p2 = VEC_P2[c];
        in.p3 = VEC_P3[d];
        for (unsigned e = 0u; e < VEC_N(VEC_FLAGS); ++e)
        for (unsigned f = 0u; f < VEC_N(VEC_MANUAL); ++f)
        for (unsigned g = 0u; g < VEC_N(VEC_SEQ); ++g)
        for (unsigned i = 0u; i < VEC_N(VEC_MODE); ++i)
        for (unsigned j = 0u; j < VEC_N(VEC_TXRX); ++j) {
            in.atas_flags = VEC_FLAGS[e];
            in.manual_flags = VEC_MANUAL[f];
            in.atas_seq_state = VEC_SEQ[g];
            in.mode_flags = VEC_MODE[i];
            in.tx_rx_state = VEC_TXRX[j];
            h = hash_outcome(h, &in);
        }
        out[block++] = h;
    }
}

static char vec_text[32768];
static size_t vec_used;

static void emit(const char *text) {
    size_t n = strlen(text);
    assert(vec_used + n < sizeof vec_text);
    memcpy(vec_text + vec_used, text, n);
    vec_used += n;
}

static void emit_bytes(const char *label, const uint8_t *v, size_t n) {
    char line[160];
    snprintf(line, sizeof line, "%s:\t.byte ", label);
    emit(line);
    for (size_t i = 0u; i < n; ++i) {
        snprintf(line, sizeof line, "%s0x%02x", i ? ", " : "", v[i]);
        emit(line);
    }
    emit("\n");
}

static const char *vector_file(void) {
    static uint32_t hashes[VEC_BLOCKS];
    char line[160];
    vector_hashes(hashes);
    vec_used = 0u;
    emit("; Generated by patches/cat-atas-tune/test_host.c --emit from the C model.\n"
         "; Do not edit; see the comment above VEC_SEL in test_host.c.\n"
         "\t.section .rodata\n");
    emit_bytes("vec_sel", VEC_SEL, VEC_N(VEC_SEL));
    emit_bytes("vec_len", VEC_LEN, VEC_N(VEC_LEN));
    emit_bytes("vec_p2", VEC_P2, VEC_N(VEC_P2));
    emit_bytes("vec_p3", VEC_P3, VEC_N(VEC_P3));
    emit_bytes("vec_flags", VEC_FLAGS, VEC_N(VEC_FLAGS));
    emit_bytes("vec_manual", VEC_MANUAL, VEC_N(VEC_MANUAL));
    emit_bytes("vec_seq", VEC_SEQ, VEC_N(VEC_SEQ));
    emit_bytes("vec_mode", VEC_MODE, VEC_N(VEC_MODE));
    emit_bytes("vec_txrx", VEC_TXRX, VEC_N(VEC_TXRX));
    const uint8_t sizes[] = {
        (uint8_t)VEC_N(VEC_SEL), (uint8_t)VEC_N(VEC_LEN), (uint8_t)VEC_N(VEC_P2),
        (uint8_t)VEC_N(VEC_P3), (uint8_t)VEC_N(VEC_FLAGS), (uint8_t)VEC_N(VEC_MANUAL),
        (uint8_t)VEC_N(VEC_SEQ), (uint8_t)VEC_N(VEC_MODE), (uint8_t)VEC_N(VEC_TXRX)};
    emit_bytes("vec_size", sizes, sizeof sizes);
    emit("\t.align 2\n"
         "vec_vals:\t.long vec_sel, vec_len, vec_p2, vec_p3, vec_flags\n"
         "\t.long vec_manual, vec_seq, vec_mode, vec_txrx\n");
    snprintf(line, sizeof line, "\t.equ vec_blocks, %u\n", (unsigned)VEC_BLOCKS);
    emit(line);
    emit("vec_hash:\n");
    for (size_t i = 0u; i < VEC_BLOCKS; ++i) {
        snprintf(line, sizeof line, "%s0x%08lx%s", i % 6u ? ", " : "\t.long ",
                 (unsigned long)hashes[i], (i % 6u == 5u || i + 1u == VEC_BLOCKS) ? "\n" : "");
        emit(line);
    }
    vec_text[vec_used] = '\0';
    return vec_text;
}

static void test_vector_file_is_current(const char *path) {
    static char have[sizeof vec_text];
    const char *want = vector_file();
    FILE *f = fopen(path, "rb");
    if (f == NULL) {
        fprintf(stderr, "missing %s: regenerate with --emit (see test_host.c)\n", path);
        exit(1);
    }
    size_t n = fread(have, 1u, sizeof have - 1u, f);
    fclose(f);
    have[n] = '\0';
    if (strcmp(have, want) != 0) {
        fprintf(stderr, "%s is stale: regenerate with --emit (see test_host.c)\n", path);
        exit(1);
    }
}

int main(int argc, char **argv) {
    if (argc == 2 && strcmp(argv[1], "--emit") == 0) {
        fputs(vector_file(), stdout);
        return 0;
    }
    test_other_selections_are_stock();
    test_atas_selection_ignores_upper_menu_bits();
    test_starts_on_idle_receive();
    test_start_is_idempotent_while_requested_or_tuning();
    test_start_refusals();
    test_stop();
    test_jog_and_unknown_atas_values();
    test_plain_values_fall_back_to_stock();
    test_read_answer();

    /* __FILE__ is the path the compiler was given; mise runs from the root. */
    char path[512];
    snprintf(path, sizeof path, "%s", __FILE__);
    char *slash = strrchr(path, '/');
    snprintf(slash ? slash + 1 : path, sizeof path - (size_t)(slash ? slash + 1 - path : 0),
             "test_vectors.s");
    test_vector_file_is_current(path);
    puts("cat-atas-tune host C tests: passed");
    return 0;
}
