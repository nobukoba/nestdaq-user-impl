#pragma once
#include <thread>
#include <atomic>
#include <exception>
#include <cerrno>

// Separate REQ socket so the STOP interrupt on FairMQ channels cannot discard EOS.
class Request {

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
    Request(void* ctx,const std::string& endpoint,uint64_t id,int ms):stream(id) {
        check(ctx && ms>0,"invalid timeout or context");
        sock.reset(zmq_socket(ctx,ZMQ_REQ));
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

// XPUB/SUB is confined to this process. The subscriber exclusively owns the
// legacy EICrecon REQ socket. Never block the FairMQ data path on its ACK.
class MonitorLink {
    using Socket = std::unique_ptr<void,decltype(&zmq_close)>;
    std::unique_ptr<void,decltype(&zmq_ctx_term)> ctx{zmq_ctx_new(),zmq_ctx_term};
    Socket pub{nullptr,zmq_close};
    std::unique_ptr<Request> direct;
    std::atomic<bool> failed{false};
    std::thread worker;

    void consume(Socket sub, std::string endpoint, uint64_t id, int ms) noexcept {
        try {
            Request sink(ctx.get(),endpoint,id,ms);
            uint64_t seq=0;
            for (;;) {
                zmq_msg_t msg;
                check(zmq_msg_init(&msg)==0,"message init failed");
                std::unique_ptr<zmq_msg_t,decltype(&zmq_msg_close)> guard(&msg,zmq_msg_close);
                int n=zmq_msg_recv(&msg,sub.get(),0);
                if(n<0 && zmq_errno()==EINTR) continue;
                check(n>=0,"subscriber stopped");
                if(n==0) { sink.send(seq); return; }
                sink.send(seq,static_cast<Bytes>(zmq_msg_data(&msg)),n);
                acked=++seq;
            }
        } catch(const std::exception& e) {
            failed=true;
            std::fprintf(stderr,"Monitor subscriber: %s\n",e.what());
        }
    }

public:
    uint64_t dropped=0;
    std::atomic<uint64_t> acked{0};
    MonitorLink(const std::string& endpoint,uint64_t id,int ms,unsigned hwm) {
        check(ctx && hwm<=4096 && ms>0,"bad monitor configuration");
        if(!hwm) {
            direct=std::make_unique<Request>(ctx.get(),endpoint,id,ms);
            return;
        }
        int limit=hwm, one=1, zero=0, wait=3000;
        pub.reset(zmq_socket(ctx.get(),ZMQ_XPUB));
        Socket sub(zmq_socket(ctx.get(),ZMQ_SUB),zmq_close);
        const char* address="inproc://mxtf-monitor";
        check(pub && sub &&
              !zmq_setsockopt(pub.get(),ZMQ_LINGER,&zero,sizeof zero) &&
              !zmq_setsockopt(pub.get(),ZMQ_XPUB_NODROP,&one,sizeof one) &&
              !zmq_setsockopt(pub.get(),ZMQ_SNDHWM,&limit,sizeof limit) &&
              !zmq_setsockopt(pub.get(),ZMQ_RCVTIMEO,&wait,sizeof wait) &&
              !zmq_setsockopt(pub.get(),ZMQ_SNDTIMEO,&ms,sizeof ms) &&
              !zmq_setsockopt(sub.get(),ZMQ_RCVHWM,&limit,sizeof limit) &&
              !zmq_setsockopt(sub.get(),ZMQ_SUBSCRIBE,"",0) &&
              !zmq_bind(pub.get(),address) && !zmq_connect(sub.get(),address),
              "cannot configure monitor XPUB/SUB");
        unsigned char subscription=0;
        check(zmq_recv(pub.get(),&subscription,1,0)==1 && subscription==1,
              "monitor subscription missing");
        worker=std::thread(&MonitorLink::consume,this,std::move(sub),endpoint,id,ms);
    }
    ~MonitorLink() {
        if(worker.joinable()) { zmq_ctx_shutdown(ctx.get()); worker.join(); }
    }
    bool offer(uint64_t seq,Bytes data,size_t size) {
        if(direct) { direct->send(seq,data,size); return true; }
        // Only advance the ETZ1 and FlatBuffer sequence on successful enqueue.
        if(!failed && zmq_send(pub.get(),data,size,ZMQ_DONTWAIT)==int(size)) return true;
        if(!failed && zmq_errno()!=EAGAIN) failed=true;
        ++dropped;
        return false;
    }
    bool finish(uint64_t seq) {
        if(direct) { direct->send(seq); return true; }
        // EOS travels behind all accepted frames. It must never be sampled out.
        if(failed || zmq_send(pub.get(),nullptr,0,0)!=0) zmq_ctx_shutdown(ctx.get());
        worker.join();
        return !failed && acked==seq;
    }
};
