/* Host reference for ABI 1. The H8 and dual-MCU tests call the real code. */
#include <assert.h>
#include <stdint.h>
#include <string.h>

enum { RESET, FREE, ACTIVE, CLEANUP };
struct workspace {
    uint32_t token;
    uint16_t ticks;
    uint8_t phase, reason;
    uint8_t data[96];
};

static uint32_t acquire(struct workspace *w, unsigned owner, unsigned size, unsigned ttl)
{
    if (w->phase != FREE || !owner || owner >= 255 || !size || size > sizeof w->data ||
        !ttl || ttl > UINT16_MAX || w->token >> 8 == 0xffffff) return 0;
    w->token = ((w->token & ~255u) + 256) | owner;
    w->ticks = ttl;
    w->reason = 0;
    memset(w->data, 0, sizeof w->data);
    w->phase = ACTIVE;
    return w->token;
}

static void finish(struct workspace *w, uint32_t token, uint8_t reason)
{
    if (w->phase == ACTIVE && token == w->token) {
        w->reason = reason;
        w->phase = CLEANUP;
    }
}

static void confirm(struct workspace *w, uint32_t token)
{
    if (w->phase == CLEANUP && token == w->token) w->phase = FREE;
}

int main(void)
{
    struct workspace w = {0};
    assert(sizeof w == 104 && !acquire(&w, 1, 1, 1));
    w.phase = FREE;
    assert(!acquire(&w, 0, 1, 1) && !acquire(&w, 255, 1, 1));
    assert(!acquire(&w, 1, 0, 1) && !acquire(&w, 1, 97, 1));
    assert(!acquire(&w, 1, 1, 0) && !acquire(&w, 1, 1, 65536));
    uint32_t previous = 0;
    for (unsigned i = 0; i < 10000; ++i) {
        unsigned owner = i % 254 + 1;
        uint32_t t = acquire(&w, owner, i % 96 + 1, 2);
        assert(t && (t & 255) == owner && t > previous);
        for (unsigned j = 0; j < sizeof w.data; ++j) assert(!w.data[j]);
        memset(w.data, 0xa5, sizeof w.data);
        struct workspace saved = w;
        finish(&w, previous, 9);
        confirm(&w, t);
        assert(!acquire(&w, owner, 1, 1) && !acquire(&w, 3, 1, 1));
        assert(!memcmp(&saved, &w, sizeof w));
        finish(&w, t, 7);
        finish(&w, t, 8);
        confirm(&w, previous);
        assert(w.phase == CLEANUP && w.reason == 7 && !acquire(&w, 2, 2, 2));
        confirm(&w, t);
        assert(w.phase == FREE);
        previous = t;
    }
    w.token = 0xffffff01;
    assert(!acquire(&w, 1, 1, 1));
    return 0;
}
