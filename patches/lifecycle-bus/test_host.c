/* Reference model: one foreground pass, immutable ordered subscribers. */
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>

enum event { INIT, TICK, CANCEL, CLEANUP };
struct bus {
    bool initialized;
    uint8_t pending;
    unsigned subscribers;
};

static void request(struct bus *b, uint8_t reason)
{
    if (!b->pending) b->pending = reason;
}

static unsigned pass(struct bus *b, bool slow, uint16_t *log)
{
    uint8_t reason = b->pending;
    b->pending = 0;
    unsigned n = 0;
    const enum event order[] = { INIT, CANCEL, CLEANUP, TICK };
    for (unsigned p = 0; p < 4; ++p) {
        enum event e = order[p];
        if (e == INIT && b->initialized) continue;
        if (e == TICK && !slow) continue;
        if (e >= CANCEL && !reason) continue;
        for (unsigned i = 0; i < 8; ++i) {
            if (!(b->subscribers & (1u << i))) continue;
            log[n++] = (e >= CANCEL ? reason << 8 : 0) | e << 4 | i;
        }
    }
    b->initialized = true;
    return n;
}

int main(void)
{
    for (unsigned mask = 0; mask < 256; ++mask) {
        struct bus b = { .subscribers = mask };
        uint16_t log[32];
        request(&b, 0);
        request(&b, 7);
        request(&b, 8);
        unsigned n = pass(&b, true, log), k = 0;
        const unsigned expected[] = { 0, 0x720, 0x730, 0x10 };
        for (unsigned j = 0; j < 4; ++j)
            for (unsigned i = 0; i < 8; ++i)
                if (mask & (1u << i)) assert(log[k++] == expected[j] + i);
        assert(n == k && b.pending == 0);
        assert(pass(&b, false, log) == 0);
        assert(pass(&b, true, log) == n / 4);
    }
    return 0;
}
