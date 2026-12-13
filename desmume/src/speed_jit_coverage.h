// DeSmuME Speed experiment. GPL-3.0-or-later.
// Track every physical main-RAM page that has contributed instructions to
// the current JIT cache, not just block entry points. False positives are OK.
#ifndef DESMUME_SPEED_JIT_COVERAGE_H
#define DESMUME_SPEED_JIT_COVERAGE_H
#include <stdint.h>
#include <string.h>
class SpeedJitCoverage {
    enum { PageShift = 8, PageSize = 1 << PageShift, PageCount = 0x400000 / PageSize };
    unsigned char pages[PageCount];
public:
    SpeedJitCoverage() { clear(); }
    void clear() { memset(pages, 0, sizeof(pages)); }
    void mark(uint32_t address, uint32_t length) {
        while (length) {
            uint32_t chunk = PageSize - (address & (PageSize - 1));
            if (chunk > length) chunk = length;
            if ((address & 0x0F000000u) == 0x02000000u)
                pages[(address & 0x003FFFFFu) >> PageShift] = 1;
            address += chunk;
            length -= chunk;
        }
    }
    bool needsReset(uint32_t address, unsigned length) const {
        // Only the canonical 4 MiB RAM range is eligible. All other writes
        // retain the original behavior. A 24-bit write is a 32-bit RMW.
        if (address < 0x02000000u || address >= 0x02400000u || length < 1 || length > 4)
            return true;
        unsigned width = length == 3 ? 4 : length;
        uint32_t first = address & ~(uint32_t)(width - 1);
        uint32_t last = first + width - 1;
        return pages[(first & 0x003FFFFFu) >> PageShift] ||
               pages[(last & 0x003FFFFFu) >> PageShift];
    }
};
#endif
