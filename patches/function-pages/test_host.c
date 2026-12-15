/* Reference model for the two bookkeeping decisions in the MODS grid.
 * The actual hook locations and PANEL layout are tested in RadioSim. */
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>

static bool intercept(uint8_t next, unsigned count, bool open, bool grid_rx) {
    return next == 0 && count && !open && grid_rx;
}

static unsigned move(unsigned index, unsigned count, bool reverse) {
    if (reverse) return index ? index - 1 : count - 1;
    return index + 1 < count ? index + 1 : 0;
}

int main(void) {
    assert(!intercept(0, 0, false, true));
    for (unsigned n = 1; n <= 6; ++n) {
        assert(intercept(0, n, false, true));
        assert(!intercept(0, n, true, true));
        assert(!intercept(0, n, false, false));
        for (unsigned i = 1; i < 6; ++i) assert(!intercept(i, n, false, true));
        for (unsigned i = 0; i < n; ++i) {
            assert(move(i, n, false) == (i + 1) % n);
            assert(move(i, n, true) == (i + n - 1) % n);
        }
    }
    puts("function-pages: stock wrap and cursor bounds passed");
    return 0;
}
