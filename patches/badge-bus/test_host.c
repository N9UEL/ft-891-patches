/* Layout policy in slot numbers L0..4 = 0..4 and R0..4 = 5..9. */
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>

static unsigned choose(unsigned occupied, unsigned hint, bool compact) {
    static const unsigned pairs[] = {1, 7, 2, 6, 3, 8, 0, 5};
    static const unsigned singles[] = {2, 7, 3, 8, 1, 6, 4, 9, 0, 5};
    unsigned best = 0;
    for (unsigned i = 0; i < sizeof pairs / sizeof *pairs; i++) {
        unsigned mask = 3u << pairs[i];
        if (mask & occupied) continue;
        if (mask == hint) return hint;
        if (!best) best = mask;
    }
    if (best || !compact) return best;
    for (unsigned i = 0; i < sizeof singles / sizeof *singles; i++) {
        unsigned mask = 1u << singles[i];
        if (mask & occupied) continue;
        if (mask == hint) return hint;
        if (!best) best = mask;
    }
    return best;
}

int main(void) {
    assert(choose(0, 0, true) == 6);
    assert(choose(6, 0, true) == (3u << 7));
    assert(choose(0, 3u << 7, true) == (3u << 7));
    assert(choose(0, 1, true) == 6); /* upgrade compact */
    for (unsigned mask = 0; mask < 1024; ++mask) {
        for (unsigned reserve = 0; reserve < 4; ++reserve) {
            unsigned used = mask | (reserve << 5);
            for (unsigned client = 0; client < 4; ++client) {
                unsigned free_bits = 1023u ^ used;
                unsigned adjacent = free_bits & (free_bits >> 1) & ~(1u << 4);
                unsigned grant = choose(used, 0, true);
                assert(!(grant & used));
                assert(grant < 1024);
                assert((grant != 0) == (free_bits != 0));
                assert(choose(used, grant, true) == grant);
                if (adjacent) {
                    assert((grant & (grant >> 1) & adjacent) != 0);
                    assert(choose(used, 0, false) == grant);
                } else {
                    assert((grant & (grant - 1)) == 0);
                    assert(choose(used, 0, false) == 0);
                }
                used |= grant;
            }
        }
    }
    return 0;
}
