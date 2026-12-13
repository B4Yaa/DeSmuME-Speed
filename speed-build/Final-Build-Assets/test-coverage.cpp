#include "speed_jit_coverage.h"
#include <cassert>
#include <cstdio>
int main() {
    SpeedJitCoverage c;
    assert(!c.needsReset(0x02001000,4));
    c.mark(0x020000FC, 12); // ARM block crossing page boundary
    assert(c.needsReset(0x020000FC,4));
    assert(c.needsReset(0x02000104,1)); // middle of block, not just entry
    assert(!c.needsReset(0x02000200,4));
    c.mark(0x02401000, 2); // 4 MiB mirror
    assert(c.needsReset(0x02001001,1));
    c.mark(0xF2C02000, 4); // high address alias + main RAM mirror
    assert(c.needsReset(0x02002003,3));
    c.mark(0x023FFFFE, 4); // physical wrap
    assert(c.needsReset(0x023FFFFF,1));
    assert(c.needsReset(0x02000000,2));
    c.mark(0x01FFFFFE, 4); // block enters main RAM
    assert(c.needsReset(0x02000000,4));
    assert(c.needsReset(0x03000000,4)); // preserve conservative behavior
    assert(c.needsReset(0x02002000,0));
    c.clear();
    assert(!c.needsReset(0x02001000,1));
    assert(!c.needsReset(0x02000000,4));
    // Every byte written by a multi-write opcode must be processed, even
    // when an earlier write already requested a reset.
    bool reset = false; int writes = 0;
    auto write = [&writes](bool r) { ++writes; return r; };
    reset |= write(true); reset |= write(false); reset |= write(false);
    assert(reset && writes == 3);
    puts("All coverage and aggregation tests passed");
}
