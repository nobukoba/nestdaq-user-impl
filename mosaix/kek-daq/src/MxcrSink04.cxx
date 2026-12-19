#include <fairmq/Device.h>
#include <fairmq/runDevice.h>

#include <cstdint>
#include <fcntl.h>
#include <unistd.h>
#include <cerrno>
#include <system_error>
#include <iomanip>
#include <sstream>
#include <memory>
#include <string>
#include <stdexcept>


namespace bpo = boost::program_options;

class MxcrSink : public fair::mq::Device
{
private:
    std::string inChannel;
    std::string outputFile;

    int raw = -1;
    void Save(const uint8_t* ptr, size_t size)
    {
        while (size) {
            auto count = write(raw,ptr,size);
            if (count<0 && errno==EINTR) continue;
            if (count<=0) throw std::system_error(count<0?errno:EIO,std::generic_category(),outputFile);
            ptr+=count;
            size-=count;
        }
    }


    uint64_t totalBytes = 0;
    uint64_t totalMessages = 0;

    bool HandleData(FairMQMessagePtr& msg, int)
    {
        size_t n = msg->GetSize();

        if (n == 0)
            return true;

        Save(static_cast<const uint8_t*>(msg->GetData()),n);

        totalBytes += n;
        ++totalMessages;

        if (totalMessages == 1 ||
            totalMessages % 100 == 0) {

            LOG(info) << "MXCR bytes saved: "
                      << totalBytes
                      << " messages: "
                      << totalMessages;
        }

        return true;
    }

protected:
    void InitTask() override
    {
        inChannel =
            fConfig->GetProperty<std::string>("in");

        outputFile =
            fConfig->GetProperty<std::string>("output-file");

        OnData(inChannel, &MxcrSink::HandleData);
    }

    void PreRun() override
    {
        totalBytes = 0;
        totalMessages = 0;

        outputFile=fConfig->GetProperty<std::string>("output-file");
        const std::string token="{:06d}";
        auto pos=outputFile.find(token);
        if(pos!=std::string::npos) {
            auto n=std::stoll(fConfig->GetProperty<std::string>("run_number"));
            if(n<1) throw std::runtime_error("Invalid run number");
            std::ostringstream formatted;
            formatted << std::setfill('0') << std::setw(6) << n;
            outputFile.replace(pos,token.size(),formatted.str());
        }
        raw=open(outputFile.c_str(),O_WRONLY|O_CREAT|O_EXCL|O_CLOEXEC,0640);
        if(raw<0) throw std::system_error(errno,std::generic_category(),outputFile);

        LOG(info) << "Saving MXCR data to "
                  << outputFile;
    }

    void PostRun() override
    {
        int failure=fdatasync(raw)<0 ? errno : 0;
        if(close(raw)<0 && !failure) failure=errno;
        raw=-1;
        if(failure) throw std::system_error(failure,std::generic_category(),outputFile);
        LOG(info)<<"MXCR closed "<<outputFile<<" saved="<<totalBytes;
        LOG(info) << "Total MXCR bytes saved: "
                  << totalBytes;

        LOG(info) << "Total messages received: "
                  << totalMessages;
    }
};

void addCustomOptions(bpo::options_description& options)
{
    options.add_options()
        ("in",
         bpo::value<std::string>()->default_value("in"),
         "FairMQ input channel")

        ("output-file",
         bpo::value<std::string>()->default_value("received.mxcr"),
         "MXCR output file");
}

std::unique_ptr<fair::mq::Device>
getDevice(FairMQProgOptions&)
{
    return std::make_unique<MxcrSink>();
}
