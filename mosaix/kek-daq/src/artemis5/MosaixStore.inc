// One complete, bounded TF at a time. Never expose a partly appended TF
// to GetTimeFrame, or connect a second PULL to the main DAQ output.
struct FrameSource : art::TDataSource {
    Ptr bytes=nullptr;
    long size=0, pos=0;
    Int_t IsPrepared() override { return pos<size; }
    Int_t Read(char* dst,const Int_t& n) override {
        require(n>=0 && n<=size-pos,"EventStore read bounds");
        memcpy(dst,bytes+pos,n);
        pos+=n;
        return n;
    }
    Int_t Seek(Long_t offset,Int_t origin) override {
        long p=(origin==SEEK_SET?0:origin==SEEK_CUR?pos:size)+offset;
        require(p>=0 && p<=size,"EventStore seek bounds");
        pos=p;
        return 0;
    }
};
struct MosaixStore : art::v1::TStreamingEventStore {
    art::TEventCollection events;
    art::TConditionBit condition;
    FrameSource source;
    Monitor& monitor;
    std::ofstream output{"/tmp/hits.bin",std::ios::binary};
    MosaixStore(Monitor& m):monitor(m) {
        SetName("MyTStreamingEventStore");
        auto params=new art::TParameterStrings;
        params->Add("EventHeaderName",{"eventheader"});
        params->Add("OutputTransparency",{"0"});
        params->Add("RunHeadersName",{"runheader"});
        params->Add("SegmentedData",{"segdata"});
        params->Add("StartFrame",{"0"});
        params->Add("IsOnline",{"1"});
        SetParameters(params);
        events.Add("condition",&condition,kTRUE);
        InitProc(&events);
        std::cout<<"MyTStreamingEventStore IsOnline="<<fIsOnline.Value()<<std::endl;
        require(!IsError() && fIsOnline.Value()==1,"EventStore initialization");
        fDataSource=&source;
    }
    ~MosaixStore() override { fDataSource=nullptr; }
    Bool_t GetHeartBeatFrame() override {
        require(GetTimeFrame() && fNumSources==5 && source.pos==source.size &&
                fHeaderTF->GetTimeFrameID()==monitor.next,"EventStore TF");
        monitor.frame(source.bytes,source.size,(Ptr)fBuffer);
        if(monitor.live ? monitor.count>0 : (monitor.next>42336 && monitor.next<=51836)) {
            static_assert(sizeof(Pixel)==16,"pixel layout");
            unsigned hdr[]={monitor.count-1,unsigned(monitor.hits.size())};
            output.write((char*)hdr,sizeof hdr);
            if(hdr[1]) output.write((char*)monitor.hits.data(),hdr[1]*sizeof(Pixel));
            if(monitor.live || monitor.count%32==0 || monitor.count==9500) output.flush();
            require(output.good(),"track stream write");
        }
        return kTRUE;
    }
    void consume(Ptr b,unsigned n) {
        require(n>=24+5*84 && u32(b+12)==24 && u32(b+20)==5,"TF shape");
        source.bytes=b; source.size=n; source.pos=0;
        if(monitor.live && monitor.opening) {
            monitor.next=u32(b+16);
            std::ofstream("/tmp/first-trigger")<<monitor.next;
        }
        auto before=monitor.next;
        PreProcess();
        Process();
        require(monitor.next==before+1,"EventStore failed to advance");
        source.bytes=nullptr;
    }
};
