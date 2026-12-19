#include <JANA/JApplication.h>
#include <JANA/JEvent.h>
#include <JANA/JEventProcessor.h>
#include <edm4eic/TrackerHitCollection.h>
#include <edm4hep/EventHeaderCollection.h>
#include <nlohmann/json.hpp>
#include <fstream>
#include <mutex>

namespace {
class Live04Reco final : public JEventProcessor {
    std::ofstream out;
    std::mutex lock;
public:
    Live04Reco() {
        SetLevel(JEventLevel::Timeslice);
        out.exceptions(std::ios::failbit | std::ios::badbit);
        out.open("/data/receiver/reco.jsonl");
    }
    void Process(const std::shared_ptr<const JEvent>& event) override {
        auto number=event->GetCollection<edm4hep::EventHeader>("EventHeader")->at(0).getEventNumber();
        auto hits=event->GetCollection<edm4eic::TrackerHit>("MosaixRecHits");
        auto data=nlohmann::json::array();
        for(auto h:*hits) {
            auto pos=h.getPosition();
            data.push_back({h.getCellID(),h.getTime(),pos.x,pos.y,pos.z});
        }
        std::lock_guard<std::mutex> guard(lock);
        out<<nlohmann::json::array({number,data}).dump()<<std::endl;
    }
};
}
extern "C" void InitPlugin(JApplication* app) {
    InitJANAPlugin(app);
    app->Add(new Live04Reco);
}
