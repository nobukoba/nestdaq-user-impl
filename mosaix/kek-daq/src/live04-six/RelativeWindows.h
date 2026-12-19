#pragma once
#include "LiveWindows.h"
#include <cstddef>
#include <cstdint>
#include <stdexcept>

namespace live_windows {
// Private live04 HBF type. The TRIGGER stays absolute, only DATA is rebased.
constexpr uint16_t relative_type = 0x5701;
constexpr uint16_t width04 = 12;

inline uint16_t read16(const uint8_t* p) { return p[0] | (p[1]<<8); }

// Input is one STFB output copy, without metadata and including closing TRIGGER.
// The first observed DATA is not necessarily the first window (zero suppression).
inline void rebase(uint8_t* p, size_t left, uint16_t previous, bool gap, uint32_t trigger, unsigned fem) {
    if (left<20 || read16(p+left-20)!=2)
        throw std::runtime_error("missing closing TRIGGER");
    const uint16_t end=read16(p+left-18);
    Starts starts;
    // Preserve the existing tile correction only for proven full 12-window blocks.
    // Partial blocks retain the trigger origin, including any leading holes.
    if (gap) starts.fill(uint16_t(end-width04));
    else starts=base(p,left,previous,trigger,fem);
    left-=20;
    while (left) {
        if (left<4) throw std::runtime_error("short MXCR record");
        const auto tag=read16(p), n=read16(p+2);
        const size_t len=tag==3 ? 16 : 28+2*n;
        if ((tag!=1 && tag!=3 && tag!=4) || len>left)
            throw std::runtime_error("invalid MXCR record");
        if (tag==1) {
            const auto w=read16(p+4);
            const auto tile=read16(p+12);
            if (tile>=starts.size() || read16(p+14)) throw std::runtime_error("bad DATA tile");
            const auto start=starts[tile];
            // Keep out-of-window records out of range for MXTFB diagnostics.
            const uint16_t local=uint16_t(w-start);
            for (unsigned i=0;i<n;++i) {
                auto word=p+28+2*i;
                const auto v=read16(word);
                if ((n==1 && (v&0xf000)==0xe000) ||
                    (i>0 && i+1<n && (v&0xfc00)==0xac00)) {
                    if (*word!=uint8_t(w)) throw std::runtime_error("bad DATA window");
                    *word=uint8_t(local);
                }
            }
            p[4]=uint8_t(local);
            p[5]=uint8_t(local>>8);
        }
        p+=len;
        left-=len;
    }
}
}
