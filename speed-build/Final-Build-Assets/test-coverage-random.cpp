#include "speed_jit_coverage.h"
#include <cassert>
#include <random>
#include <vector>
int main(){SpeedJitCoverage c;std::vector<unsigned char> oracle(0x400000);std::mt19937 rng(761);for(int i=0;i<10000;i++){if(i%1000==0){c.clear();std::fill(oracle.begin(),oracle.end(),0);}uint32_t a=0x02000000+(rng()%0x1000000);unsigned n=1+rng()%401;c.mark(a,n);for(unsigned j=0;j<n;j++)if(((a+j)&0x0F000000)==0x02000000)oracle[(a+j)&0x3fffff]=1;for(int k=0;k<16;k++){uint32_t q=0x02000000+(rng()%0x400000);unsigned l=1+rng()%4,w=l==3?4:l;uint32_t f=q&~(w-1);bool hit=false;for(unsigned j=0;j<w;j++)hit|=oracle[(f+j)&0x3fffff];assert(!hit||c.needsReset(q,l));}}}
