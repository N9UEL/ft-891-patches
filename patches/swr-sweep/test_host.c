/* Check all supported centers and both edges of the 41-point span. */
#include <assert.h>
#include <stdint.h>

static unsigned lower_edge(uint32_t hz) {
    if (hz > 14350000) return 0;
    unsigned center = (hz + 500) / 1000;
    if ((7101 <= center && center <= 7199) || (14101 <= center && center <= 14249))
        return center - 100;
    return 0;
}

int main(void) {
    assert(lower_edge(7100499) == 0);
    assert(lower_edge(7199500) == 0);
    assert(lower_edge(14100499) == 0);
    assert(lower_edge(14249500) == 0);
    assert(lower_edge(14200370) == 14100);
    assert(lower_edge(UINT32_MAX) == 0);
    for (unsigned khz = 0; khz <= 56000; ++khz) {
        unsigned lo = lower_edge(khz * 1000);
        if (!lo) continue;
        assert(lo + 5 * 20 == khz);
        assert((lo > 7000 && lo + 200 < 7300) || (lo > 14000 && lo + 200 < 14350));
    }
    return 0;
}
