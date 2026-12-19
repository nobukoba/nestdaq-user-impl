// Match the streaming-v1 dictionary in the pinned spadi-devel-full image.
#define HAVE_ZMQ_H 1
#define HAVE_REDIS_H 1
#include <TEventCollection.h>
#include <TConditionBit.h>
#include <TDataSource.h>
#include <TStreamingEventStoreV1.h>
#include <TStreamingHeaderTFV1.h>
#include <TEventHeader.h>
#define MOSAIX_ARTEMIS_STORE
#include "TrackView.h"
#include "Online.C"
extern "C" void RunMosaixStore(const char* file,bool checkOnly) {
    Online(file,checkOnly);
}
