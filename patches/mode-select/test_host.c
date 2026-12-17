/* Independent model of the picker and the effective-mode hook contract. */
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>

enum { LEFT, CENTER, RIGHT };
enum { LSB, USB, STOCK }; /* STOCK delegates to the original dispatcher. */

static unsigned effective(unsigned mode, unsigned menu, bool allowed) {
    return allowed && mode < 2 && (menu & 3) == 2 ? mode : STOCK;
}

struct state {
    uint8_t menu, flags, mode;
    unsigned saves;
};

static void accept(struct state *vfo, unsigned cell, unsigned hz, bool permitted) {
    if (!permitted)
        return;
    bool standard_usb = (hz >= 5000000 && hz < 5500000) || hz >= 10000000;
    unsigned usb = cell == CENTER ? standard_usb : cell == RIGHT;
    vfo->mode = (vfo->mode & 0xf0) | usb;
    vfo->flags = (vfo->flags & 0x7f) | (usb << 7);
    if ((vfo->menu & 3) != 2) {
        vfo->menu = (vfo->menu & 0xfc) | 2;
        vfo->saves++;
    }
}

int main(void) {
    static const struct { unsigned hz, standard; } cases[] = {
        {4999999, LSB}, {5000000, USB}, {5499999, USB}, {5500000, LSB},
        {9999999, LSB}, {10000000, USB},
    };
    for (unsigned menu = 0; menu <= 255; ++menu) {
        for (unsigned mode = 0; mode <= 10; ++mode) {
            assert(effective(mode, menu, false) == STOCK);
            unsigned expected = (menu % 4 == 2 && mode <= USB) ? mode : STOCK;
            assert(effective(mode, menu, true) == expected);
        }
        for (unsigned i = 0; i < sizeof cases / sizeof cases[0]; ++i) {
            const unsigned modes[] = {LSB, cases[i].standard, USB};
            for (unsigned cell = LEFT; cell <= RIGHT; ++cell) {
                struct state vfo = {menu, 0x55, 0xa2, 0};
                accept(&vfo, cell, cases[i].hz, false);
                assert(vfo.mode == 0xa2 && vfo.flags == 0x55);
                assert(vfo.menu == menu && !vfo.saves);
                accept(&vfo, cell, cases[i].hz, true);
                assert(vfo.mode == 0xa0 + modes[cell]);
                assert(vfo.flags == (modes[cell] == USB ? 0xd5 : 0x55));
                assert(vfo.menu == (menu & 0xfc) + 2);
                accept(&vfo, cell, cases[i].hz, true);
                assert(vfo.saves == ((menu & 3) != 2));
            }
        }
    }
    puts("mode-select: effective mode, VFO and menu choices passed");
    return 0;
}
