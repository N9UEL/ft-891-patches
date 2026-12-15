#include <assert.h>
#include "tx_bus.h"

int main(void) {
    txb_state_t s = { .held_keys = 1, .panel_link = 0x80, .tx_band_allowed = 1 };
    for (unsigned owner = 0; owner <= 255; ++owner) {
        if (owner == TXB_QUICK_TUNE) continue;
        txb_run_rx(&s, owner);
        assert(!s.active);
    }
    txb_run_rx(&s, TXB_QUICK_TUNE);
    for (unsigned owner = 0; owner <= 255; ++owner) {
        if (owner == TXB_QUICK_TUNE) continue;
        txb_cancel(&s, owner);
        assert(!txb_status(&s, owner));
        assert(s.active == (TXB_REQUEST | TXB_POWER_LOCK));
    }
    txb_cancel(&s, TXB_QUICK_TUNE);
    assert(s.active == TXB_POWER_LOCK && !s.ticks);
    txb_run_rx(&s, TXB_QUICK_TUNE);
    assert(s.active == TXB_POWER_LOCK && !s.ticks);
    txb_on_seq_poll(&s);
    assert(!s.active);
    return 0;
}
