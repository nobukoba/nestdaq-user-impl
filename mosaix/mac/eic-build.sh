cmake -S localDetEICrecon/experimental/telescope -B build/daq-monitor -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON -DTELESCOPE_BUILD_MOSAIX_MONITORING=ON -DTELESCOPE_BUILD_MOSAIX_SPLITTING=ON -DTELESCOPE_BUILD_STREAMING_SERIALIZATION=ON -DTELESCOPE_BUILD_ZMQ_TRANSPORT=ON -DTELESCOPE_BUILD_ZMQ_EVENT_SOURCE=ON
cmake --build build/daq-monitor -j3 --target TelescopeStreaming MosaixParentAudit MosaixSplitting MosaixMonitoring MosaixZmqTransportTest
mkdir -p external/jsroot-7.10.1
cp "$(root-config --prefix)/share/root/js/build/jsroot.js" external/jsroot-7.10.1/
ctest --test-dir build/daq-monitor -R '^MosaixZmqTransportTest$' --output-on-failure --no-tests=error
echo '9b249e68171cea7018377f195670ddf559aeb45144e1df190e7059d5e167dda8  external/jsroot-7.10.1/jsroot.js' | sha256sum -c -
