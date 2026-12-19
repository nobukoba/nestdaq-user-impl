R__LOAD_LIBRARY(/tmp/libMosaixStore.so)
extern "C" void RunMosaixStore(const char*,bool);
void ArtemisOnline(const char* file="/stream/stream.tf",bool checkOnly=false) {
    RunMosaixStore(file,checkOnly);
}
