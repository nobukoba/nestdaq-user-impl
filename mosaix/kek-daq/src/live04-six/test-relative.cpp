// Standalone offline checks: g++ -std=c++17 test-relative.cpp -o /tmp/test-relative
#include "RelativeWindows.h"
#include <cassert>
#include <vector>

int main() {
    using namespace live_windows;
    std::vector<uint16_t> words;
    auto data=[&](uint16_t w, bool empty) {
        words.insert(words.end(),{1,uint16_t(empty?1:6),w,1,0,0,0,0,0,0,0,0,0,0});
        if (empty) words.push_back(0xe000|(w&255));
        else words.insert(words.end(),{0xa000,uint16_t(0xac00|(w&255)),0x0101,
                                       uint16_t(0xae00|(w&255)),0x0242,0xb000});
    };
    auto close=[&](uint16_t start, bool gap, uint16_t end) {
        words.insert(words.end(),{2,end,123,0,0,0,0,0,0,0});
        rebase(reinterpret_cast<uint8_t*>(words.data()),words.size()*2,start,gap,123,6);
        assert(words[words.size()-9]==end && words[words.size()-8]==123);
    };
    data(65534,false); data(1,true); close(65534,false,10);
    assert(words[2]==0 && words[15]==0xac00 && words[16]==0x0101 && words[17]==0xae00);
    assert(words[22]==3 && words[34]==0xe003);
    words.clear(); data(113,true); close(110,false,122);
    assert(words[2]==3); // suppressed leading windows
    words.clear(); data(110,true); data(123,true); close(110,true,134);
    assert(words[2]>=12 && words[17]==1);
    words.clear(); for(int w=109;w<=120;++w)data(w,true);
    close(110,false,122);
    for(int i=0;i<12;++i)assert(words[15*i+2]==i);
    words.clear(); data(110,true); words[14]^=1;
    try { close(110,false,122); assert(false); } catch (const std::runtime_error&) {}
}
