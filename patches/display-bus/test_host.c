/* Reference contract for the fixed operating-frame callbacks. */
#include <assert.h>
#include <stdint.h>

static unsigned display_slots(uint8_t opcode, uint32_t first, uint32_t second) {
    const uint32_t slots[] = {first, second};
    unsigned order = 0;
    if (opcode == 0x20u) {
        for (unsigned i = 0; i < 2; ++i) {
            if (slots[i] >= 0x40000u && slots[i] < 0x60000u && !(slots[i] & 1u)) {
                order = order * 10u + i + 1u;
            }
        }
    }
    return order;
}

int main(void) {
    assert(display_slots(0x20, 0x40000, 0x5fffe) == 12);
    assert(display_slots(0x20, 0x40000, 0xffffffff) == 1);
    assert(display_slots(0x20, 0x3fffe, 0x5fffe) == 2);
    assert(display_slots(0x20, 0x40001, 0x60000) == 0);
    assert(display_slots(0x20, 0, 0xffffffff) == 0);
    assert(display_slots(0x43, 0x40000, 0x5fffe) == 0);
    return 0;
}
