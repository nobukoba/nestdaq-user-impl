#include "../mxtf5/LiveWindows.h"
// ARTEMIS / ROOT batch macro for the KEK 9500-TF slice.
#include <THttpServer.h>
#include <TRootSniffer.h>
#include <TCanvas.h>
#include <TH2D.h>
#include <TBox.h>
#include <TPaveText.h>
#include <TSystem.h>
#include <TStyle.h>
#include <fstream>
#include <iostream>
#include <vector>
#include <cstring>
#include <stdexcept>
#include <chrono>
R__LOAD_LIBRARY(libRHTTP)

namespace mosaix_monitor {
using Ptr = const unsigned char*;
unsigned u16(Ptr b) { return b[0]+256u*b[1]; }
unsigned u32(Ptr b) { return u16(b)+(u16(b+2)<<16); }
void require(bool ok,const char* why) { if (!ok) throw std::runtime_error(why); }
struct Pixel {unsigned p,x,y,w;};
struct Monitor {
    TCanvas view{"Overview","MOSAIX | KEK PF-AR",1500,940};
    TPaveText status{0.01,0.935,0.99,0.997,"NDC"};
    TPad grid{"Planes","",0,0,1,.93};
    TH2D* maps[5];
    int order[6]={1,0,2,3,4,5};
    const bool live=std::getenv("MOSAIX_ART_LIVE")!=nullptr;
    bool opening=true;
    unsigned next=42335, count=0, empty=0, iwc[6]={}, data[6][12]={};
    std::vector<Pixel> hits;
    Monitor() {
        gStyle->SetOptStat(0);
        gStyle->SetPalette(kViridis);
        status.SetFillColor(0); status.SetBorderSize(0); status.Draw();
        grid.Draw(); grid.Divide(3,2);
        for(int p=0;p<5;++p) {
            maps[p]=new TH2D(Form("Plane%d",p),"",118,0,944,112,0,896);
            maps[p]->SetDirectory(nullptr);
            maps[p]->SetMinimum(0.9);
        }
    }
    void draw(const char* state) {
        status.Clear();
        status.AddText(Form("MOSAIX   |   %s   |   TF %u / %s   |   last ID %s   |   %.4f s   |   off-window empty %u",
                            state,count,live?"live":"9500",opening?"-":Form("%u",next-1),count*.0006,empty));
        status.AddText("Unmasked hits / 8 x 8 pixels    |    Grey = no DATA    |    White inside tile = zero hits    |    Provisional geometry");
        for(int i=0;i<5;++i) {
            int p=order[i];
            auto h=maps[p];
            auto pad=grid.cd(i+1);
            pad->Clear(); pad->SetRightMargin(.15);
            pad->SetLogz(h->GetEntries()>0);
            h->SetTitle(Form("Plane %d   |   %.0f hits   |   %.2f kHz;U [pixel];V [pixel]",p,h->GetEntries(),
                             count?h->GetEntries()/(count*.6):0.));
            h->DrawCopy("COLZ",""); // Freeze bins and title at the same TF.
            for(int t=0;t<12;++t) {
                int x=157*(t%6), y=t<6?451:0;
                auto b=new TBox(x,y,x+156,y+444);
                b->SetBit(kCanDelete);
                if(data[p][t]) { b->SetFillStyle(0); b->SetLineColor(kGray+1); }
                else b->SetFillColor(kGray);
                b->Draw();
            }
            pad->Modified();
        }
        view.Modified(); view.Update();
    }
    void packet(Ptr r,unsigned n,unsigned p,unsigned t,unsigned start) {
        auto word=[&](unsigned i){return u16(r+28+2*i);};
        unsigned w=u16(r+4);
        bool outside=uint16_t(w-start)>=12;
        if(n==1 && (word(0)&0xf000)==0xe000) {
            require((word(0)&255)==(w&255),"empty window ID");
            if(outside) ++empty;
            return;
        }
        auto before=hits.size();
        require((live || !outside) && n>=4 && (word(0)&0xff00)==0xa000 && (word(n-1)&0xf000)==0xb000,"DATA packet/window");
        unsigned a=word(0)&255;
        require((a>>3)<2 && ((a>>1)&3)<3 && 6*(a&1)+3*(a>>3)+((a>>1)&3)==t,"GTA");
        unsigned base[]={0,38,76,116,156}, region=4;
        bool pixel=false;
        for(unsigned i=1;i+1<n;++i) {
            unsigned v=word(i);
            if((v&0xfc00)==0xac00) {
                require((region==4 || pixel) && (v&255)==(w&255),"region/window");
                region=(v>>8)&3; pixel=false;
            } else {
                unsigned col=v&63,row=v>>6;
                require(region<4 && row<444 && base[region]+col<base[region+1],"pixel");
                hits.push_back({p,157*(t%6)+base[region]+col,t<6?451+row:443-row,uint16_t(w-start)});
                pixel=true;
            }
        }
        require(pixel,"empty region");
        if(outside) {
            std::fprintf(stderr,"WARNING excluded outside IWC TF=%u P%u tile=%u w=%u start=%u hits=%zu\n",next,p,t,w,start,hits.size()-before);
            hits.resize(before);
        }
    }
    void frame(Ptr b,unsigned len,Ptr payload=nullptr) {
        require((live || next<=51836) && u32(b+12)==24 && u32(b+16)==next && u32(b+20)==5,"TF gap, duplicate or bad header");
        unsigned used=0, tiles[6][12]={};
        hits.clear();
        Ptr s=payload?payload:b+24;
        const Ptr limit=s+(len-24);
        for(int i=0;i<5;++i) {
            require(limit-s>=84 && !memcmp(s,"SUBTIME",8),"STF");
            unsigned n=u32(s+8),p=u32(s+24);
            require(n>=84 && n<=limit-s && u32(s+12)==48 && u32(s+16)==next && u32(s+28)==1,"STF length/ID");
            require(p<5 && !(used&(1u<<p)),"duplicate or invalid FemID");
            used|=1u<<p;
            require(!memcmp(s+48,"HRTBEAT",8) && u32(s+56)==n-48 && u32(s+60)==16,"HBF");
            Ptr r=s+64, end=s+n-20;
            if(opening) {
                require(end-r>=48 && !memcmp(r,"MXCRAW01",8) && u16(r+10)>=48 && u16(r+10)<=end-r,"MXCR header");
                r+=u16(r+10); if(live) r=end;
            }
            live_windows::Starts starts;
            starts.fill(iwc[p]);
            if(live && !opening) starts=live_windows::base(r,end-r+20,iwc[p],next,p);
            bool seen[12][12]={};
            while(r<end) {
                require(end-r>=4,"short record");
                unsigned k=u16(r), words=u16(r+2), size=k==3?16:28+2*words;
                require((k==1 || k==3 || k==4) && size<=end-r,"record type/length");
                if(k==1) {
                    unsigned t=u32(r+12);
                    require(!opening && t<12 && (u16(r+6)&1) && u32(r+8)==16*t,"DATA lane");
                    unsigned local=uint16_t(u16(r+4)-starts[t]);
                    if(local<12) {
                        require(!seen[t][local],"duplicate DATA window");
                        seen[t][local]=true; ++tiles[p][t];
                    }
                    packet(r,words,p,t,starts[t]);
                }
                r+=size;
            }
            require(u16(end)==2 && u32(end+4)==next,"closing TRIGGER");
            require(live || opening || uint16_t(u16(end+2)-iwc[p])==12,"IWC step");
            iwc[p]=u16(end+2);
            s+=n;
        }
        require(s==limit,"TF length");
        if(!opening && (live || next<51836)) {
            for(auto h:hits) maps[h.p]->Fill(h.x,h.y);
            for(int p=0;p<5;++p) for(int t=0;t<12;++t) data[p][t]+=tiles[p][t];
            ++count;
        }
        opening=false; ++next;
    }
    // Rewind a short read. The writer may still be appending this TF.
    template<class Sink> bool read(std::ifstream& in,Sink consume) {
        auto pos=in.tellg();
        unsigned char head[24];
        if(in.read((char*)head,24)) {
            unsigned n=u32(head+8);
            if(pos==0 && !memcmp(head,"FILESNK",8) && n==304) {in.seekg(304); return true;}
            require(!memcmp(head,"TIMEFRM",8) && n>=24 && n<=(live && opening ? 24+5*64*1024*1024 : 64*1024*1024),"TF magic/size");
            std::vector<unsigned char> buf(n);
            memcpy(buf.data(),head,24);
            if(in.read((char*)buf.data()+24,n-24)) {consume(buf.data(),n); return true;}
        }
        in.clear(); in.seekg(pos);
        return false;
    }
};
#ifdef MOSAIX_ARTEMIS_STORE
#include "MosaixStore.inc"
#endif
}

void Online(const char* file="/stream/stream.tf",bool checkOnly=false) {
    using namespace mosaix_monitor;
    Monitor m;
#ifdef MOSAIX_ARTEMIS_STORE
    MosaixStore store(m);
    auto consume=[&](Ptr b,unsigned n){ store.consume(b,n); };
#else
    auto consume=[&](Ptr b,unsigned n){ m.frame(b,n); };
#endif
    std::ifstream input(file,std::ios::binary);
    require(input.good(),"cannot open stream");
    THttpServer server("");
#ifdef MOSAIX_ARTEMIS_STORE
    TrackView tracks;
    require(server.Register("MOSAIX",&tracks.canvas),"register Tracks");
    server.AddLocation("tracks/", "/tmp/web/");
#endif
    auto serve=[&](){
#ifdef MOSAIX_ARTEMIS_STORE
        tracks.update(m.data);
#endif
        server.ProcessRequests();
        gSystem->ProcessEvents();
    };
    server.SetReadOnly(); server.SetTimer(0);
    server.GetSniffer()->SetScanGlobalDir(false);
    require(server.Register("MOSAIX",&m.view),"register Overview");
    if(!checkOnly) require(server.CreateEngine("http:127.0.0.1:5957"),"HTTP port 5957");
    using Clock=std::chrono::steady_clock;
    auto last=Clock::now(), received=last;
    m.draw("Waiting");
    bool done=false;
    while(!done) {
        bool progress=false;
        try {
            for(int i=0;i<64 && (m.live || m.next<=51836);++i) {
                if(!m.read(input,consume)) break;
                progress=true;
            }
            done=!m.live && m.next==51837;
            if(m.live && !m.opening) {
                unsigned expected;
                std::ifstream stop("/stream/expected");
                if(stop >> expected) done=m.count==expected;
            }
            if(checkOnly) require(progress,"incomplete input");
        } catch(const std::exception& e) {
            if(checkOnly) throw;
            std::cerr<<"TF "<<m.next<<": "<<e.what()<<std::endl;
            m.draw(e.what()); break;
        }
        if(progress) received=Clock::now();
        if(done || (!checkOnly && Clock::now()-last>std::chrono::milliseconds(750))) {
            m.draw(done?"Complete":m.opening?"Waiting":Clock::now()-received>std::chrono::seconds(2)?"Idle":"Receiving");
            last=Clock::now();
        }
        if(!checkOnly) {
            serve();
            if(!progress) gSystem->Sleep(25);
        }
    }
    if(done) {
        std::cout<<"TF="<<m.count<<" outsideEmpty="<<m.empty<<" hits";
        for(auto h:m.maps) std::cout<<" "<<h->GetEntries();
        std::cout<<std::endl;
    }
    if(checkOnly) {
        std::string json;
        require(server.GetSniffer()->Produce("Objects/MOSAIX/Overview","root.json","",json),"HTTP serialization");
        unsigned expected[]={60467,7865,70750,13417,21584,325734};
        require(m.live ? m.count>0 : (m.count==9500 && m.empty==12),"reference TF counts");
        for(int p=0;p<5;++p) require((m.live || m.maps[p]->GetEntries()==expected[p]) &&
            json.find(Form("Plane%d",p))!=std::string::npos,"reference plane/JSON");
        std::cout<<"Objects/MOSAIX/Overview/root.json bytes="<<json.size()<<std::endl;
        server.Unregister(&m.view);
        return;
    }
    for(;;) {serve(); gSystem->Sleep(25);}
}
