/*
 * Behavioral model for patches/cat-atas-tune (MAIN 01-10).
 *
 * Original code (MIT). Keep this pure C99 model in lockstep with entry.s so
 * host C unit tests can exhaustively check every AC request offline.
 */

#ifndef FT891_CAT_ATAS_TUNE_H
#define FT891_CAT_ATAS_TUNE_H

#include <stdint.h>

#define CAT_TUNER_ATAS 2u             /* Menu 16-15 (0xff8e09 & 7) */
#define CAT_ATAS_REQUEST 0x80u        /* 0xff2054 bit 7: start queued for state 0 */
#define CAT_ATAS_BUSY 0x20u           /* 0xff2054 bit 5: auto tune or jog running */
#define CAT_ATAS_MANUAL 0x80u         /* 0xff2055 bit 7: manual jog active */
#define CAT_ALIGNMENT 0x80u           /* 0xff2023 bit 7: service alignment */

typedef enum {
    CAT_AC_STOCK,  /* tail-jump to stock cat_cmd_ac (0x01990e) */
    CAT_AC_ERROR,  /* ?; */
    CAT_AC_OK,     /* accepted, nothing to do, no reply */
    CAT_AC_START,  /* call atas_tune_key_toggle (0x01df56), no reply */
    CAT_AC_ABORT,  /* jump to atas_abort_to_stop_state (0x01e2d8), no reply */
    CAT_AC_CANCEL, /* clear the queued start bit, no reply */
    CAT_AC_ANSWER  /* reply "AC02<answer_p3>;" */
} CatAcAction;

typedef struct {
    uint8_t tuner_select;   /* 0xff8e09 */
    uint8_t param_len;      /* r3l / 0xff8204 */
    uint8_t p2;             /* 0xff81cb */
    uint8_t p3;             /* 0xff81cc */
    uint8_t atas_flags;     /* 0xff2054 */
    uint8_t manual_flags;   /* 0xff2055 */
    uint8_t atas_seq_state; /* 0xff8b7f */
    uint8_t mode_flags;     /* 0xff2023 */
    uint8_t tx_rx_state;    /* 0xff23fc */
} CatAcInput;

static inline uint8_t cat_atas_answer_p3(const CatAcInput *in) {
    if ((in->manual_flags & CAT_ATAS_MANUAL) != 0u) {
        return (uint8_t)'0';
    }
    if ((in->atas_flags & (CAT_ATAS_REQUEST | CAT_ATAS_BUSY)) != 0u) {
        return (uint8_t)'3';
    }
    return (uint8_t)'0';
}

static inline CatAcAction cat_atas_start(const CatAcInput *in) {
    if ((in->manual_flags & CAT_ATAS_MANUAL) != 0u) {
        return CAT_AC_ERROR;
    }
    if ((in->atas_flags & (CAT_ATAS_REQUEST | CAT_ATAS_BUSY)) != 0u) {
        return CAT_AC_OK;
    }
    if (in->atas_seq_state != 0u || (in->mode_flags & CAT_ALIGNMENT) != 0u ||
        in->tx_rx_state != 0u) {
        return CAT_AC_ERROR;
    }
    return CAT_AC_START;
}

static inline CatAcAction cat_atas_stop(const CatAcInput *in) {
    if ((in->manual_flags & CAT_ATAS_MANUAL) != 0u) {
        return CAT_AC_ERROR;
    }
    if ((in->atas_flags & CAT_ATAS_BUSY) != 0u) {
        return CAT_AC_ABORT;
    }
    return CAT_AC_CANCEL;
}

static inline CatAcAction cat_atas_ac(const CatAcInput *in) {
    if ((in->tuner_select & 7u) != CAT_TUNER_ATAS) {
        return CAT_AC_STOCK;
    }
    if (in->param_len == 0u) {
        return CAT_AC_ANSWER;
    }
    if (in->param_len != 3u) {
        return CAT_AC_STOCK;
    }
    if (in->p2 == (uint8_t)'2') {
        if (in->p3 == (uint8_t)'3') {
            return cat_atas_start(in);
        }
        if (in->p3 == (uint8_t)'0') {
            return cat_atas_stop(in);
        }
        return CAT_AC_ERROR;
    }
    if (in->p3 == (uint8_t)'2') {
        return cat_atas_start(in);
    }
    if (in->p3 == (uint8_t)'0') {
        return cat_atas_stop(in);
    }
    return CAT_AC_STOCK;
}

#endif
