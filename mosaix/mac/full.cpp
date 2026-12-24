// Align the six MXCR streams on common trigger IDs, with bounded read-ahead.
#include <algorithm>
#include <array>
#include <cstdint>
#include <fstream>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <vector>
using namespace std;
using Bytes = vector<unsigned char>;
unsigned u16(const Bytes& b, size_t i) { return b.at(i) | (unsigned(b.at(i+1))<<8); }
unsigned u32(const Bytes& b, size_t i) { return u16(b,i) | (u16(b,i+2)<<16); }

struct Frame {
    Bytes trigger;
    int64_t begin;
};
struct Plane {
    string path;
    ifstream in;
    ofstream out;
    map<int64_t,Frame> frames;
    int64_t first=-1, last=-1;
    map<int64_t,array<Bytes,12>> windows;
    int64_t clock=0, emittedUntil=-1;
    unsigned origin=0, irregular=0;
    uint64_t repeated=0;
    bool ended=false;
    size_t trailing=0;
    static constexpr int lag=32;

    void check(bool ok, string reason) const {
        if (!ok) throw runtime_error(path+": "+reason+" near trigger "+to_string(last));
    }
    bool read(Bytes& b, size_t size) {
        size_t pos=b.size();
        b.resize(size);
        in.read(reinterpret_cast<char*>(b.data()+pos),size-pos);
        if (in) return true;
        check(in.eof() && !in.bad() && last>=0,"read error or truncated header");
        trailing=pos+in.gcount();
        cerr<<"Partial trailing record after "<<last<<": "<<trailing<<" bytes in "<<path<<endl;
        ended=true;
        return false;
    }
    void write(const Bytes& b) {
        out.write(reinterpret_cast<const char*>(b.data()),b.size());
    }
    void init(string file, string dst) {
        path=file;
        in.open(file,ios::binary);
        check(bool(in),"cannot open");
        Bytes header;
        read(header,48);
        const auto size=u16(header,10);
        check(string(header.begin(),header.begin()+8)=="MXCRAW01" &&
              u16(header,8)==2 && size>=48 && u32(header,16)==size-48,"bad MXCR header");
        read(header,size);
        out.exceptions(ios::failbit|ios::badbit);
        out.open(dst,ios::binary);
        write(header);
        advance();
        check(first>=0,"no TRIGGER");
    }
    void advance() {
        Bytes b;
        while (true) {
            if (in.peek()==EOF) {
                check(in.eof() && !in.bad(),"read failed");
                ended=true;
                return;
            }
            b.clear();
            if (!read(b,4)) return;
            unsigned tag=u16(b,0), n=u16(b,2);
            check(tag>=1 && tag<=4,"bad record type");
            if (!read(b,tag==2 ? 20 : tag==3 ? 16 : 28+2*n)) return;
            if (tag==2) {
                int64_t id=u32(b,4);
                if (first<0) first=id;
                else {
                    check(id==last+1,"nonconsecutive TRIGGER "+to_string(id));
                    unsigned width=uint16_t(n-origin);
                    check(width>0 && width<=255,"invalid trigger width");
                    if (width!=12) ++irregular;
                    clock+=width;
                }
                last=id;
                origin=n;
                frames[id]={std::move(b),clock};
                return;
            }
            if (tag!=1 || last<0) continue;
            unsigned w=u16(b,4), tile=u32(b,12);
            int delta=int16_t(w-origin);
            int64_t window=clock+delta;
            check(n>0 && tile<12,"bad DATA");
            if (n==1) check((u16(b,28)&0xf0ff)==(0xe000|(w&255)),"bad empty marker");
            if (window<emittedUntil) {
                check(n==1 || emittedUntil<0,"late nonempty DATA beyond read-ahead");
                continue;
            }
            auto& slot=windows[window][tile];
            if (!slot.empty() && n==1) continue;
            // Distinct packets can share a tile and window. Preserve both payloads.
            if (slot.size()>30) {
                slot.insert(slot.end(),b.begin(),b.end());
                ++repeated;
            } else slot=std::move(b);
        }
    }
    bool ready(int64_t id) {
        while (!ended && last<=id+lag) {
            advance();
            frames.erase(frames.begin(),frames.lower_bound(id));
            if (last>=id) windows.erase(windows.begin(), windows.lower_bound(frames.at(id).begin));
            else windows.erase(windows.begin(),windows.lower_bound(clock));
        }
        return last>id;
    }
    void emit(int64_t id,bool opening) {
        auto& frame=frames.at(id);
        if (opening) write(frame.trigger);
        emittedUntil=frames.at(id+1).begin;
        auto end=windows.lower_bound(emittedUntil);
        for (auto it=windows.lower_bound(frame.begin);it!=end;++it)
            for (const auto& b:it->second) if (!b.empty()) write(b);
        windows.erase(windows.begin(),end);
        write(frames.at(id+1).trigger);
        frames.erase(id);
    }
};

int main(int argc,char** argv) try {
    if (argc!=8) throw runtime_error("expected output directory and six layer slots");
    string dir=argv[1];
    vector<Plane> planes;
    vector<int> layers;
    for (int i=0;i<6;i++) if (*argv[i+2]) layers.push_back(i);
    if (layers.size()<5) throw runtime_error("expected five or six MXCR paths");
    planes.resize(layers.size());
    int64_t start=0;
    for (size_t i=0;i<layers.size();i++) {
        planes[i].init(argv[layers[i]+2],dir+"/input/plane"+to_string(layers[i])+".mxcr");
        start=max(start,planes[i].first);
        cout<<argv[layers[i]+2]<<" first="<<planes[i].first<<endl;
    }
    ofstream info(dir+"/range.txt");
    info.exceptions(ios::failbit|ios::badbit);
    info<<"opening "<<start<<endl;
    int64_t id=start;
    for (;;++id) {
        bool ok=true;
        for (auto& p:planes) if (!p.ready(id)) ok=false;
        if (!ok) break;
        for (auto& p:planes) p.emit(id,id==start);
        if ((id-start)%256==0) for (auto& p:planes) p.out.flush();
        if ((id-start+1)%10000==0) cout<<"Prepared "<<id-start+1<<" TF"<<endl;
    }
    if (id==start) throw runtime_error("no common complete TF");
    array<int64_t,6> sizes{};
    size_t index=0;
    for (auto& p:planes) {
        sizes[layers[index++]]=p.out.tellp();
        p.out.close();
        info<<p.path<<" first="<<p.first<<" read_through="<<p.last<<" irregular_width="<<p.irregular<<" extra_nonempty="<<p.repeated<<" partial_bytes="<<p.trailing<<" eof="<<p.ended<<endl;
    }
    cout<<"Common interval ("<<start<<", "<<id<<"] = "<<id-start<<" TF"<<endl;
    info<<"closing "<<id<<endl;
    ofstream target(dir+"/target");
    target.exceptions(ios::failbit|ios::badbit);
    target<<id-start<<endl;
    target.close();
    ofstream marker(dir+"/input/done");
    marker.exceptions(ios::failbit|ios::badbit);
    for (auto n:sizes) marker<<n<<" ";
    marker<<endl;
    return 0;
} catch(const exception& e) {
    cerr<<"Full replay failed: "<<e.what()<<endl;
    return 1;
}
