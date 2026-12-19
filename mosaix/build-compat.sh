set -eu
cd /work
src=localDetEICrecon/experimental/telescope
cp /adapter/convert.h "$src/streaming/"
if [ "${MOSAIX_RUN9500:-0}" = 1 ]; then
  sed -i '1i#define MOSAIX_RUN9500 1' "$src/streaming/convert.h"
fi
flatc --cpp --scoped-enums -o "$src/streaming" /adapter/MosaixTimeframe.fbs
sed -i '/telescopeFlatBuffer = 1,/a\  mosaixFlatBuffer = 3,' streaming/zeromq/include/TelescopeZmqTransport.h
sed -i '/if (encoding != PayloadEncoding::none \&\&/a\      encoding != PayloadEncoding::mosaixFlatBuffer \&\&
/if ((message.header.encoding != PayloadEncoding::telescopeFlatBuffer \&\&/a\           message.header.encoding != PayloadEncoding::mosaixFlatBuffer \&\&' streaming/zeromq/src/TelescopeZmqTransport.cc
sed -i '1i#include "convert.h"
 /auto received = std::move(item->message);/a\  if (received.encoding == eic::telescope::streaming::transport::PayloadEncoding::mosaixFlatBuffer) { received.payload=convertMXTF(received.payload,received.sequence); received.encoding=eic::telescope::streaming::transport::PayloadEncoding::telescopeFlatBuffer; }' "$src/streaming/TelescopeZmqEventSource.cc"
cmake -S "$src" -B build/tf -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON -DTELESCOPE_BUILD_STREAMING_SERIALIZATION=ON -DTELESCOPE_BUILD_ZMQ_TRANSPORT=ON -DTELESCOPE_BUILD_ZMQ_EVENT_SOURCE=ON
cmake --build build/tf -j4 --target TelescopeStreaming MosaixParentAudit
