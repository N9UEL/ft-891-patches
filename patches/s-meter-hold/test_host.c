/* Compare the integer display mapping with the nearest scale legend. */
#include <assert.h>
#include <stdlib.h>

static int reading(int columns) {
    int unit = columns ? 1 + (columns + 1) / 6 : 0;
    return unit > 15 ? 15 : unit;
}

int main(void) {
    for (int value = 0; value < 256; ++value) {
        int cols = (value * 98 + 128) >> 8;
        int best = 0, distance = cols;
        for (int i = 1; i <= 15; ++i) {
            int d = abs(cols - (2 + (i - 1) * 6));
            if (d <= distance) {
                best = i;
                distance = d;
            }
        }
        assert(reading(cols) == best);
    }
    assert(reading(38) == 7 && reading(50) == 9);
    assert(reading(62) == 11 && reading(74) == 13);
    return 0;
}
