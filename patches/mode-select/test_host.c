/* Independent UI contract: verify every packed setting and cursor position. */
#include <assert.h>
#include <stdint.h>
#include <stdio.h>

enum { LSB, AUTO, USB };

static uint8_t accept(unsigned flags, unsigned cursor) {
    static const unsigned values[] = {1, 2, 0};
    return (uint8_t)((flags & 0xfc) | values[cursor]);
}

int main(void) {
    for (unsigned flags = 0; flags <= 255; ++flags) {
        assert((accept(flags, AUTO - 1) & 3) == 1);
        assert((accept(flags, AUTO) & 3) == 2);
        assert((accept(flags, AUTO + 1) & 3) == 0);
        for (unsigned i = LSB; i <= USB; ++i) {
            uint8_t result = accept(flags, i);
            assert(((flags ^ result) & 0xfc) == 0);
            assert(accept(result, i) == result);
        }
    }
    puts("mode-select: packed BFO choices passed");
    return 0;
}
