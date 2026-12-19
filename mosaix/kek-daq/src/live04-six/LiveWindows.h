#pragma once
#include <cstdint>
#include <array>
#include <cstdio>
#include <stdexcept>
namespace live_windows {
// Only rebase a complete consecutive block. Counter arithmetic wraps at 65536.
using Starts=std::array<uint16_t,12>;
inline Starts base(const uint8_t* p,size_t left,uint16_t origin,unsigned tf,unsigned plane) {
    auto u=[](const uint8_t* b){ return unsigned(b[0])+256u*b[1]; };
    struct Range { int lo=32768,hi=-32769; uint16_t mask=0; };
    Range ranges[12];
    while(left>20){
        if(left-20<4) throw std::runtime_error("short MXCR record");
        unsigned k=u(p), size=k==3?16:28+2*u(p+2);
        if((k!=1 && k!=3 && k!=4)||size>left-20) throw std::runtime_error("invalid MXCR record");
        if(k==1){
            int d=int(uint16_t(u(p+4)-origin+32768))-32768;
            auto tile=u(p+12);
            if(tile>=12 || u(p+14)) throw std::runtime_error("invalid DATA tile");
            auto& r=ranges[tile];
            if(d<r.lo)r.lo=d;
            if(d>r.hi)r.hi=d;
            r.mask|=1u<<((d+65536)%12);
        }
        p+=size; left-=size;
    }
    if(left!=20 || u(p)!=2) throw std::runtime_error("missing closing TRIGGER");
    unsigned step=uint16_t(u(p+2)-origin);
    if(step!=12) std::fprintf(stderr,"IWC step TF=%u P%u step=%u\n",tf,plane,step);
    Starts result;
    result.fill(origin);
    unsigned shifted=0;
    for(unsigned t=0;t<12;++t){
        auto& r=ranges[t];
        if(r.hi-r.lo==11 && r.mask==4095 && r.lo!=0){
            result[t]=uint16_t(origin+r.lo);
            shifted|=1u<<t;
        }
    }
    if(shifted && (tf<32 || tf%1000==0)) std::fprintf(stderr,"IWC rebase TF=%u P%u tile_mask=0x%x\n",tf,plane,shifted);
    return result;
}
}
