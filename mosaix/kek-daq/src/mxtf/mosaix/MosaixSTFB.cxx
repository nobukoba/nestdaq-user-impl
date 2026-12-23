#include <fairmq/runFairMQDevice.h>
#include <fairmq/Device.h>
#include "../SubTimeFrameHeader.h"
#include "../HeartbeatFrameHeader.h"
#include <chrono>
#include <cstring>
#include <fstream>
#include <thread>
#include <vector>

namespace po = boost::program_options;
using STF = SubTimeFrame::Header;
using HBF = HeartbeatFrame::Header;
static_assert(sizeof(STF)==48 && sizeof(HBF)==16);
static uint16_t get16(const uint8_t* p) { return p[0] | (p[1]<<8); }
static uint32_t get32(const uint8_t* p) { return get16(p) | (uint32_t(get16(p+2))<<16); }

class MosaixSTFB : public FairMQDevice {
    std::ifstream file;
    uint64_t offset=0;
    std::string completion;
    unsigned fem=0;
    int sendTimeoutMs=3000;
    uint32_t previous=0;
    uint64_t sent=0;
    bool first=true, eof=false;
    std::vector<uint8_t> pending;
    size_t pos=0;
    static constexpr size_t limit=64*1024*1024-sizeof(STF)-sizeof(HBF);

    void PreRun() override {
        fem=fConfig->GetProperty<unsigned>("fem-id");
        if (fem>=6) throw std::runtime_error("set --fem-id 0..5");
        sendTimeoutMs=fConfig->GetProperty<int>("stf-send-timeout-ms");
        if(sendTimeoutMs<=0) throw std::runtime_error("expected positive STF send timeout");
        completion=fConfig->GetProperty<std::string>("completion-file");
        auto path=fConfig->GetProperty<std::string>("mxcr-file");
        if (!path.empty()) {
            file.open(path,std::ios::binary);
            if (!file) throw std::runtime_error("cannot open MXCR input");
        }
        offset=sent=pos=0;
        first=true; eof=false;
        pending.clear();
    }

    void emit(uint32_t id) {
        if (sent && id!=previous+1u) throw std::runtime_error("nonconsecutive TRIGGER ID");
        STF s{};
        HBF h{};
        h.length=sizeof(h)+pos;
        s.length=sizeof(s)+h.length;
        s.timeFrameId=id;
        s.femId=fem;
        s.numMessages=1;
        auto us=std::chrono::duration_cast<std::chrono::microseconds>(
            std::chrono::system_clock::now().time_since_epoch()).count();
        s.timeSec=us/1000000;
        s.timeUSec=us%1000000;
        auto a=NewMessage(sizeof(s)), b=NewMessage(h.length);
        std::memcpy(a->GetData(),&s,sizeof(s));
        std::memcpy(b->GetData(),&h,sizeof(h));
        std::memcpy(static_cast<uint8_t*>(b->GetData())+sizeof(h),pending.data(),pos);
        FairMQParts parts;
        parts.AddPart(std::move(a));
        parts.AddPart(std::move(b));
        if (Send(parts,"out",0,sendTimeoutMs)<0) {
            if (NewStatePending()) return;
            throw std::runtime_error("STF send failed");
        }
        ++sent;
        previous=id;
        pending.erase(pending.begin(),pending.begin()+pos);
        pos=0;
    }

    // Consume as many complete records as available. Never cut a variable-length DATA.
    void consume(const uint8_t* bytes,size_t n) {
        while (n && !NewStatePending()) {
            size_t take=std::min(n,limit-pending.size());
            if (!take) throw std::runtime_error("STF exceeds 64 MiB");
            pending.insert(pending.end(),bytes,bytes+take);
            n-=take; bytes+=take;
            if (first) {
                if (pending.size()<48) continue;
                auto p=pending.data();
                unsigned header=get16(p+10);
                if (std::memcmp(p,"MXCRAW01",8) || get16(p+8)!=2 || header<48 || get32(p+16)!=header-48)
                    throw std::runtime_error("invalid MXCR v2 header");
                if (pending.size()<header) continue;
                pos=header;
                first=false;
            }
            while (pending.size()-pos>=4 && !NewStatePending()) {
                auto p=pending.data()+pos;
                auto tag=get16(p);
                if (tag<1 || tag>4) throw std::runtime_error("unknown MXCR tag");
                size_t len=tag==2 ? 20 : tag==3 ? 16 : 28+2*get16(p+2);
                if (pending.size()-pos<len) break;
                pos+=len;
                if (tag==2) emit(get32(p+4));
            }
        }
    }

    bool ConditionalRun() override {
        if (eof) {
            std::this_thread::sleep_for(std::chrono::milliseconds(20));
        } else if (file.is_open()) {
            uint8_t buf[32768];
            file.read(reinterpret_cast<char*>(buf),sizeof(buf));
            if (file.bad()) throw std::runtime_error("MXCR read failed");
            offset+=file.gcount();
            consume(buf,file.gcount());
            if (file.eof()) {
                if (!completion.empty()) {
                    std::ifstream sizes(completion);
                    uint64_t expected=0;
                    for (unsigned i=0;i<=fem;i++) sizes>>expected;
                    if (!sizes || offset<expected) {
                        file.clear();
                        file.seekg(offset);
                        if (!file) throw std::runtime_error("MXCR seek failed");
                        std::this_thread::sleep_for(std::chrono::milliseconds(40));
                        return true;
                    }
                    if (offset!=expected) throw std::runtime_error("MXCR size mismatch");
                }
                eof=true;
                if (first || pos!=pending.size()) throw std::runtime_error("truncated MXCR input");
                LOG(info)<<"MosaixSTFB EOF fem="<<fem<<" STF="<<sent<<" unclosed="<<pending.size();
            }
        } else {
            FairMQParts input;
            auto status=Receive(input,"in",0,100);
            if (status<0 && !NewStatePending() && status!=static_cast<int>(fair::mq::TransferCode::timeout))
                throw std::runtime_error("MXCR receive failed");
            if (status>0) for (auto& m:input)
                consume(static_cast<const uint8_t*>(m->GetData()),m->GetSize());
        }
        return true;
    }

    void PostRun() override {
        if (file.is_open()) file.close();
        file.clear();
        if (!pending.empty()) LOG(warn)<<"Discarding "<<pending.size()<<" unclosed MXCR bytes";
        LOG(info)<<"MosaixSTFB fem="<<fem<<" STF="<<sent;
    }
};

void addCustomOptions(po::options_description& opts) {
    opts.add_options()
        ("fem-id",po::value<unsigned>()->default_value(6),"MOSAIX number 0..5")
        ("stf-send-timeout-ms",po::value<int>()->default_value(3000),"send timeout during downstream backpressure")
        ("completion-file",po::value<std::string>()->default_value(""),"wait for this marker at temporary EOF")
        ("mxcr-file",po::value<std::string>()->default_value(""),"replay file instead of channel in");
}
FairMQDevicePtr getDevice(const FairMQProgOptions&) { return new MosaixSTFB; }
