#include "RelativeWindows.h"
#include "LiveWindows.h"
#include <fairmq/runFairMQDevice.h>
#include <fairmq/Device.h>
#include <nlohmann/json.hpp>
#include <zmq.h>
#include "MosaixTimeframe_generated.h"
#include <array>
#include <bitset>
#include <cstring>
#include <memory>
#include <set>
#include <sstream>
#include <stdexcept>
#include <vector>

namespace fb = eic::telescope::streaming::mosaix_fb;
namespace po = boost::program_options;
using Json = nlohmann::json;
using Bytes = const uint8_t*;
using Origins = std::array<uint16_t,6>;

static void check(bool ok, const char* why) {
    if (!ok) throw std::runtime_error(why);
}
static uint16_t le16(Bytes p) { return p[0] | (p[1] << 8); }
static uint32_t le32(Bytes p) { return le16(p) | (uint32_t(le16(p+2)) << 16); }

struct Decoder {
    bool afterGap=false, live=false, opening=true, initialized=false;
    Origins origin{};
    uint32_t width = 0, heartbeat = 0;
    std::array<std::bitset<12>,6> tiles{};
    std::array<size_t,6> counts{};
    std::vector<fb::Hit> hits;

    void metadata(Bytes p, size_t size, unsigned layer) {
        check(size >= 48 && !memcmp(p,"MXCRAW01",8) && le16(p+8)==2 &&
              le16(p+10)==size && le32(p+16)==size-48, "bad MXCR header");
        auto meta = Json::parse(p+48,p+size);
        check(meta.at("schema")=="mxcr-metadata-v1","bad MXCR schema");
        for (const auto& item : meta.at("tiles")) {
            auto s = item.get<std::string>();
            check(s.substr(0,3)=="UTA","bad tile label");
            auto a = Json::parse(s.substr(3)).get<std::vector<unsigned>>();
            check(a.size()==3 && a[0]<2 && a[1]<3 && a[2]<2,"bad tile address");
            tiles[layer].set(6*a[2]+3*a[0]+a[1]);
        }
    }

    void packet(Bytes p, unsigned n, unsigned layer, uint16_t w, unsigned tile, unsigned local) {
        auto word = [p](unsigned i){return le16(p+28+2*i);};
        if (n==1 && (word(0)&0xf000)==0xe000) {
            check(uint8_t(word(0))==uint8_t(w),"empty window mismatch");
            return;
        }
        check(n>=4 && (word(0)&0xff00)==0xa000 && (word(n-1)&0xf000)==0xb000,"bad chip packet");
        auto addr = word(0)&255;
        check((addr>>3)<2 && ((addr>>1)&3)<3 &&
              unsigned(6*(addr&1)+3*(addr>>3)+((addr>>1)&3))==tile,"GTA mismatch");
        constexpr unsigned x[] = {0,38,76,116,156};
        unsigned region = 4;
        bool pixel = false;
        for (unsigned i=1;i+1<n;++i) {
            auto v = word(i);
            if ((v&0xfc00)==0xac00) {
                check((region==4 || pixel) && uint8_t(v)==uint8_t(w),"bad region/window");
                region = (v>>8)&3;
                pixel = false;
            } else {
                unsigned row=v>>6, col=v&63;
                check(region<4 && row<444 && x[region]+col<x[region+1],"invalid pixel");
                hits.emplace_back(layer,tile,x[region]+col,row,local);
                ++counts[layer];
                pixel = true;
            }
        }
        check(pixel,"missing pixel");
    }

    void body(Bytes p, size_t left, unsigned layer, bool relative) {
        if (opening) {
            check(left>=48 && le16(p+10)<=left,"truncated MXCR header");
            auto size=le16(p+10);
            metadata(p,size,layer);
            p+=size; left-=size;
            if(live && left>20) { p+=left-20; left=20; }
            check(left==20 && le16(p)==2 && le32(p+4)==heartbeat,"opening boundary");
            origin[layer]=le16(p+2);
            return;
        }
        live_windows::Starts starts;
        starts.fill(relative ? 0 : origin[layer]);
        if(!relative && live && width==12 && !afterGap) starts=live_windows::base(p,left,origin[layer],heartbeat,layer);
        std::set<uint32_t> seen;
        Bytes prior[12][12]={};
        while (left) {
            check(left>=4,"truncated record");
            unsigned kind=le16(p), n=le16(p+2);
            if (kind==2) {
                check(left==20 && le32(p+4)==heartbeat,"bad closing TRIGGER");
                check((live && width==12) || uint16_t(le16(p+2)-origin[layer])==width,"unexpected trigger width");
                origin[layer]=le16(p+2);
                return;
            }
            check(kind==1 || kind==3 || kind==4,"unknown MXCR record");
            unsigned size = kind==3 ? 16 : 28+2*n;
            check(size<=left,"truncated MXCR record");
            if (kind==1) {
                auto w=le16(p+4);
                auto tile=le32(p+12);
                check(tile<12 && tiles[layer][tile] && (le16(p+6)&1) && le32(p+8)==16*tile,
                      "invalid DATA lane");
                auto start=starts[tile];
                uint16_t local=w-start;
                if (local>=width && live && n>1) {
                    auto before=hits.size();
                    packet(p,n,layer,w,tile,0);
                    counts[layer]-=hits.size()-before;
                    std::fprintf(stderr,"WARNING excluded outside IWC TF=%u P%u tile=%u w=%u start=%u hits=%zu\n",heartbeat,layer,tile,w,start,hits.size()-before);
                    hits.resize(before);
                    p+=size; left-=size;
                    continue;
                }
                if (local>=width) {
                    check(n==1 && (le16(p+28)&0xf000)==0xe000 && uint8_t(le16(p+28))==uint8_t(w), "nonempty out-of-range DATA");
                } else if (live && width==12) {
                    // Empty records have no pixels. Validate each but retain only one hit payload.
                    auto& prev=prior[tile][local];
                    if (prev) {
                        unsigned old=le16(prev+2);
                        std::fprintf(stderr,"duplicate IWC TF=%u P%u tile=%u w=%u words=%u,%u\n",
                                     heartbeat,layer,tile,w,old,n);
                        if(old>1 && n>1) {
                            check(old==n && !memcmp(prev+28,p+28,2*n),"conflicting hit payloads");
                            p+=size; left-=size;
                            continue;
                        }
                    }
                    if(!prev || n>1) prev=p;
                } else check(seen.insert(12u*local+tile).second,"duplicate window");
                packet(p,n,layer,w,tile,local);
            }
            p+=size; left-=size;
        }
        throw std::runtime_error("missing closing TRIGGER");
    }

    void convert(FairMQParts& parts, uint64_t seq) {
        check(parts.Size()==13,"expected TF + six STF/HBF pairs");
        auto size=[&](int i){return parts.At(i)->GetSize();};
        auto ptr=[&](int i){return static_cast<Bytes>(parts.At(i)->GetData());};
        auto t=ptr(0);
        check(size(0)==24 && !memcmp(t,"TIMEFRM",8) && le32(t+12)==24 && le32(t+20)==6,"bad TF");
        auto id=le32(t+16);
        opening=!initialized; initialized=true;
        const bool gap=!opening && id!=heartbeat+1u;
        if (gap && live) {
            const uint32_t delta=id-heartbeat;
            check(delta && delta<0x80000000u,"duplicate or backwards TF");
            LOG(warn)<<"TF gap previous="<<heartbeat<<" current="<<id<<" missing="<<(delta-1u);
        } else {
            check((opening ? (live || id==42335u) : !gap) && (live || id<=51836), "unexpected TF sequence");
        }
        afterGap=gap; heartbeat=id;
        hits.clear(); counts.fill(0);
        std::bitset<6> used;
        uint64_t total=24;
        for (int i=1;i<13;i+=2) {
            auto s=ptr(i), h=ptr(i+1);
            auto len=size(i+1);
            check(size(i)==48 && len>=36 && len<=64*1024*1024-48 &&
                  !memcmp(s,"SUBTIME",8) && le32(s+8)==48+len && le32(s+12)==48 &&
                  le32(s+16)==id && le32(s+28)==1,"bad STF");
            const auto fem=le32(s+24);
            const auto layer=fem==6 ? 5u : fem;  // Sixth physical input occupies logical L5.
            check(layer<6 && !used[layer],"bad FemID");
            used.set(layer);
            check(!memcmp(h,"HRTBEAT",8) && le32(h+8)==len && le16(h+12)==16,"bad HBF");
            const bool relative=le16(h+14)==live_windows::relative_type;
            check(le16(h+14)==0 || (relative && width==live_windows::width04),
                  "unsupported HBF type or window width");
            // A missing boundary can leave several triggers in one STF. Use only
            // the integration window ending at this frame's closing trigger.
            if(gap && live) {
                check(le16(h+len-20)==2 && le32(h+len-16)==id,"missing closing trigger after gap");
                origin[layer]=uint16_t(le16(h+len-18)-width);
            }
            if(live || id!=51836) body(h+16,len-16,layer,relative);
            total+=48+len;
        }
        check(total==le32(t+8),"TF length mismatch");
    }
};

// Separate REQ socket so the STOP interrupt on FairMQ channels cannot discard EOS.
class Request {
    std::unique_ptr<void,decltype(&zmq_ctx_term)> ctx{zmq_ctx_new(),zmq_ctx_term};
    std::unique_ptr<void,decltype(&zmq_close)> sock{nullptr,zmq_close};
    uint64_t stream;
    using Header=std::array<uint8_t,32>;
    Header header(unsigned kind,uint64_t seq,uint64_t size) {
        Header b{'E','T','Z','1',0,3,uint8_t(kind),uint8_t(kind==1?3:0)};
        for (int i=0;i<8;++i) {
            b[15-i]=stream>>(8*i);
            b[23-i]=seq>>(8*i);
            b[31-i]=size>>(8*i);
        }
        return b;
    }
    bool more() {
        int value=0;
        size_t n=sizeof(value);
        check(!zmq_getsockopt(sock.get(),ZMQ_RCVMORE,&value,&n),"ACK socket error");
        return value;
    }
public:
    Request(const std::string& endpoint,uint64_t id,int ms):stream(id) {
        check(ctx && ms>0,"invalid timeout or context");
        sock.reset(zmq_socket(ctx.get(),ZMQ_REQ));
        int zero=0;
        check(sock && !zmq_setsockopt(sock.get(),ZMQ_LINGER,&zero,sizeof(zero)) &&
              !zmq_setsockopt(sock.get(),ZMQ_SNDTIMEO,&ms,sizeof(ms)) &&
              !zmq_setsockopt(sock.get(),ZMQ_RCVTIMEO,&ms,sizeof(ms)) &&
              !zmq_connect(sock.get(),endpoint.c_str()),"cannot configure EICrecon socket");
    }
    void send(uint64_t seq,Bytes body=nullptr,size_t n=0) {
        auto h=header(body?1:2,seq,n);
        Header ack{};
        check(zmq_send(sock.get(),h.data(),32,ZMQ_SNDMORE)==32 &&
              zmq_send(sock.get(),body,n,0)==int(n),"ETZ1 send failure");
        check(zmq_recv(sock.get(),ack.data(),32,0)==32 && ack==header(3,seq,0) &&
              more() && zmq_recv(sock.get(),ack.data(),32,0)==0 && !more(),"invalid ACK or timeout");
    }
};

class MXTFB : public FairMQDevice {
    Decoder decoder;
    std::unique_ptr<Request> req;
    uint64_t seq=0,total=0;
    void PreRun() override {
        decoder=Decoder{};
        decoder.live=fConfig->GetProperty<unsigned>("live-input")!=0;
        seq=total=0;
        decoder.width=fConfig->GetProperty<unsigned>("windows");
        check(decoder.width && decoder.width<=65536,"set --windows in 1..65536");
        std::istringstream in(fConfig->GetProperty<std::string>("origins"));
        for (unsigned i=0;i<6;++i) {
            unsigned value;
            check((in>>value) && value<=65535 && (i==5 || in.get()==','),"expected six comma-separated origins");
            decoder.origin[i]=value;
        }
        check(in.peek()==EOF,"extra origin");
        auto stream=fConfig->GetProperty<uint64_t>("stream-id");
        if (!stream) stream=std::stoull(fConfig->GetProperty<std::string>("run_number"));
        req=std::make_unique<Request>(fConfig->GetProperty<std::string>("eic-endpoint"),stream,
                                      fConfig->GetProperty<int>("ack-timeout-ms"));
        LOG(info)<<"MXTFB stream="<<stream;
    }
    bool ConditionalRun() override {
        FairMQParts parts;
        auto received=Receive(parts,"in",0,100);
        if (received<0) {
            if (NewStatePending() || received==static_cast<int>(fair::mq::TransferCode::timeout)) return true;
            throw std::runtime_error("TF receive failure");
        }
        try {
            decoder.convert(parts,seq);
            if(decoder.opening){ LOG(info)<<"Opening TF "<<decoder.heartbeat; return true; }
            if(!decoder.live && decoder.heartbeat==51836){ LOG(info)<<"guard TF 51836; accepted="<<seq<<" hits="<<total; return true; }
            flatbuffers::FlatBufferBuilder b;
            auto hits=b.CreateVectorOfStructs(decoder.hits);
            fb::FinishTimeframeBuffer(b,fb::CreateTimeframe(b,seq,hits,0x3f));
            req->send(seq,b.GetBufferPointer(),b.GetSize());
            total+=decoder.hits.size();
            LOG(debug)<<"MXTF_ACK "<<Json{{"heartbeat_id",decoder.heartbeat},{"timeframe_id",seq},
                                           {"hits",decoder.counts},{"ack",true}}.dump();
            ++seq;
            if(decoder.live && (seq<=32 || seq%100==0)) LOG(info)<<"Live accepted="<<seq<<" hits="<<total;
        } catch (...) {
            req.reset();
            throw;
        }
        return true;
    }
    void PostRun() override {
        auto active=std::move(req);
        if (active) {
            active->send(seq);
            LOG(info)<<"MXTFB EOS ACK TF="<<seq<<" hits="<<total;
        }
    }
};

void addCustomOptions(po::options_description& opts) {
    opts.add_options()
        ("live-input",po::value<unsigned>()->default_value(0),"derive first trigger from detector")
        ("windows",po::value<unsigned>()->default_value(0),"fixed windows per TF (required)")
        ("origins",po::value<std::string>()->default_value(""),"six comma-separated synchronized origins")
        ("stream-id",po::value<uint64_t>()->default_value(0),"zero selects NestDAQ run number")
        ("eic-endpoint",po::value<std::string>()->default_value("tcp://127.0.0.1:5569"),"ETZ1 v3 REP endpoint")
        ("ack-timeout-ms",po::value<int>()->default_value(3000),"timeout per ZeroMQ operation");
}
FairMQDevicePtr getDevice(const FairMQProgOptions&) { return new MXTFB; }
