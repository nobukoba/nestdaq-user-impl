#include "MosaixTimeframe_generated.h"
#include <nlohmann/json.hpp>
#include "TelescopeTimeframeSerialization.h"
// The receiver and MXTFB must agree on the number of 50 us windows.
static auto convertMXTF(const std::vector<uint8_t>& bytes, uint64_t seq) {
  namespace fb = eic::telescope::streaming::mosaix_fb;
  using J = nlohmann::json;
  flatbuffers::Verifier verifier(bytes.data(),bytes.size());
  if (!fb::VerifyTimeframeBuffer(verifier)) throw std::runtime_error("invalid MXTF");
  auto tf=fb::GetTimeframe(bytes.data());
  if (!tf->timeframe_id() || *tf->timeframe_id()!=seq || seq>UINT32_MAX)
    throw std::runtime_error("MXTF sequence mismatch");
  J layers=J::object(), empty=J::array();
#ifdef MOSAIX_RUN9500
  constexpr unsigned width=12;
  constexpr auto issue="nominal_windows_no_tlu_physics_events";
#else
  constexpr unsigned width=10;
  constexpr auto issue="synthetic_trigger_no_physical_sync";
#endif
  auto first=width*seq;
  for(int i=0;i<6;++i){
    auto& l=layers["layer"+std::to_string(i)];
    l["issues"]=empty;
    for(auto w=first;w<first+width;++w)
      l["windows"].push_back({{"board_start_tick",{w,1}},{"board_end_tick",{w+1,1}},
        {"status","closed"},{"hits",empty},{"late_hits",empty}});
  }
  unsigned n=0;
  for(auto h:*tf->hits()){
    if(h->layer()>=6 || h->tile()>=12 || h->column()>=156 || h->row()>=444 || h->window()>=width)
      throw std::runtime_error("invalid MXTF hit");
    auto src="layer"+std::to_string(h->layer());
    layers[src]["windows"][h->window()]["hits"].push_back({{"source_id",src},{"tile",h->tile()},
      {"pixel_x",h->column()},{"pixel_z",h->row()},{"sequence",n++},{"signal",1}});
  }
  J frame={{"index",seq},{"board_start_tick",first},{"board_end_tick",first+width},{"layers",std::move(layers)},
    {"board",{{"physics_triggers",empty},{"issues",{issue}}}},
    {"publication",{{"reason","watermark"},{"missing_watermarks",empty}}},
    {"completeness","incomplete"},{"has_late_data",false},{"occupancy",n?"nonempty":"unknown"}};
  J doc={{"schema","mosaix-parent-tf-v1"},{"run",0},{"board_hz",20000},{"frame",std::move(frame)}};
  return eic::telescope::streaming::serializeMosaixTimeframe(doc.dump()).bytes;
}
