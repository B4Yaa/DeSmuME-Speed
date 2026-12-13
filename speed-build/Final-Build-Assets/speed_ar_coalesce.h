// DeSmuME Speed experiment, GPL-3.0-or-later.
#ifndef DESMUME_SPEED_AR_COALESCE_H
#define DESMUME_SPEED_AR_COALESCE_H
#include <stdint.h>
#include <stddef.h>
struct SpeedARConditionalWrite {
    uint32_t guard, expected, target, released, pressed, keyMask, keyExpected;
    template<typename Word>
    bool match(const Word (*code)[2], size_t count) {
        if (count != 5 || (code[0][0] >> 28) != 5 ||
            (code[1][0] >> 28) != 1 || code[2][0] != 0x94000130u ||
            code[3][0] != code[1][0] || code[4][0] != 0xD2000000u ||
            code[4][1] != 0 || (code[1][1] & 0xFFFF0000u) ||
            (code[3][1] & 0xFFFF0000u)) return false;
        guard = code[0][0] & 0x0FFFFFFFu;
        target = code[1][0] & 0x0FFFFFFFu;
        if (guard < 0x02000000u || guard > 0x023FFFFCu || (guard & 3) ||
            target < 0x02000000u || target > 0x023FFFFEu || (target & 1)) return false;
        // Do not optimize overlapping guard and target; keep general parser.
        if (target >= guard && target < guard + 4) return false;
        expected = code[0][1]; released = code[1][1]; pressed = code[3][1];
        keyMask = (~(code[2][1] >> 16)) & 0xFFFFu;
        keyExpected = code[2][1] & 0xFFFFu;
        return true;
    }
    bool keyMatches(uint32_t key) const { return (key & keyMask) == keyExpected; }
    uint32_t finalValue(uint32_t key) const { return keyMatches(key) ? pressed : released; }
};
#endif
