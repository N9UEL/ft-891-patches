#include <assert.h>
#include "swr_meter.h"

/* Independent oracle: compare the exact fraction against each tenth. */
static void check(unsigned f, unsigned r, unsigned scale)
{
    unsigned a = f * 128u, b = r * scale;
    unsigned lo = 10, hi = 10;
    if (f < 10 || f == 255 || r == 255 || !scale || scale == 255) {
        lo = hi = SWR_INVALID;
    } else if (a <= b || 89u * a < 109u * b) {
        lo = hi = SWR_HIGH;
    } else {
        while ((hi - 10) * a < (hi + 10) * b) ++hi;
        lo = hi - ((hi - 10) * a != (hi + 10) * b);
    }
    struct swr_tenths result = swr_sample(f, r, scale, 1);
    assert(result.floor == lo && result.ceiling == hi);
}

int main(void)
{
    for (unsigned f = 0; f <= 255; ++f) {
        for (unsigned r = 0; r <= 255; ++r) {
            /* Original ATAS clamp, including rev >= fwd and full scale. */
            unsigned lo = 99, hi = 99;
            if (f < 10) lo = hi = 255;
            else if (r < f) {
                unsigned n = 10 * (f + r), d = f - r;
                if (n / d < 99) {
                    lo = n / d;
                    hi = lo + (n % d != 0);
                }
            }
            struct swr_tenths value = swr_corrected(f, r);
            assert(value.floor == lo && value.ceiling == hi);
            for (unsigned scale = 0; scale <= 255; ++scale) check(f, r, scale);
        }
    }
    for (unsigned flag = 0; flag <= 255; ++flag) {
        struct swr_tenths result = swr_sample(100, 0, 128, flag);
        assert(result.floor == (flag == 1 ? 10 : SWR_INVALID));
        assert(result.ceiling == result.floor);
    }
    return 0;
}
