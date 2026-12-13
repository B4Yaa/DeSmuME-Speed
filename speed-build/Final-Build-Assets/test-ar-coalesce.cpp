#include "speed_ar_coalesce.h"
#include <cassert>
#include <cstdio>
#include <cstring>
#include <random>
int main() {
    uint32_t code[5][2]={{0x5219C8D0,0xFDD8F7C1},{0x1219C8D4,0x1C04},{0x94000130,0xFDFF0000},{0x1219C8D4,0x2400},{0xD2000000,0}};
    SpeedARConditionalWrite p;
    assert(p.match(code,5));
    assert(p.guard==0x0219C8D0 && p.target==0x0219C8D4);
    assert(p.finalValue(0xffff)==0x1c04 && p.finalValue(0xfdff)==0x2400);
    // Compare the final memory value and the stock reset decision for the
    // exact pattern across all possible 16-bit input register values.
    unsigned original=0, coalesced=0;
    for (unsigned key=0; key<=0xffff; ++key) {
        uint32_t old=0x2400, v=old;
        original += v!=0x1c04; v=0x1c04;
        if (((~(code[2][1]>>16)) & key & 0xffff)==(code[2][1]&0xffff)) {
            original += v!=0x2400; v=0x2400;
        }
        assert(p.finalValue(key)==v);
        coalesced += old!=v;
    }
    assert(original==98304 && coalesced==32768);
    // Holding L: stable final value, zero additional writes after transition.
    uint32_t value=0x1c04; unsigned writes=0;
    for(int i=0;i<1000;++i){uint32_t next=p.finalValue(0xfdff);writes+=next!=value;value=next;}
    assert(writes==1);
    assert(!p.match(code,4));
    uint32_t invalid[5][2];
    memcpy(invalid,code,sizeof(code));invalid[3][0]++;assert(!p.match(invalid,5));
    memcpy(invalid,code,sizeof(code));invalid[2][0]++;assert(!p.match(invalid,5));
    memcpy(invalid,code,sizeof(code));invalid[1][0]=invalid[3][0]=0x1219C8D1;assert(!p.match(invalid,5));
    memcpy(invalid,code,sizeof(code));invalid[1][0]=invalid[3][0]=0x12400000;assert(!p.match(invalid,5));
    memcpy(invalid,code,sizeof(code));invalid[1][0]=invalid[3][0]=0x1219C8D2;assert(!p.match(invalid,5));
    memcpy(invalid,code,sizeof(code));invalid[4][1]=1;assert(!p.match(invalid,5));
    std::mt19937 rng(42);
    for(int i=0;i<100000;++i){code[2][1]=rng();uint32_t k=rng()&0xffff;assert(p.match(code,5));uint32_t expect=((k & (~(code[2][1]>>16)&0xffff))==(code[2][1]&0xffff))?code[3][1]:code[1][1];assert(p.finalValue(k)==expect);}
    puts("PASS: 65536 KEYINPUT values, 100000 random conditions, held-L transition, fallback patterns");
}
