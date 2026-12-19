#include <fairmq/Device.h>
#include <fairmq/runDevice.h>

#include <cstdint>
#include <fstream>
#include <iomanip>
#include <sstream>
#include <memory>
#include <string>
#include <stdexcept>
#include <filesystem>

namespace bpo = boost::program_options;

class MxcrSink : public fair::mq::Device
{
private:
    std::string inChannel;
    std::string outputFile;

    std::ofstream file;

    uint64_t totalBytes = 0;
    uint64_t totalMessages = 0;

    bool HandleData(FairMQMessagePtr& msg, int)
    {
        size_t n = msg->GetSize();

        if (n == 0)
            return true;

        file.write(
            static_cast<const char*>(msg->GetData()),
            static_cast<std::streamsize>(n)
        );

        if (!file) {
            LOG(error) << "MXCR file write failed";
            return false;
        }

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
        if (std::filesystem::exists(outputFile))
            throw std::runtime_error(
                "Output file already exists: " + outputFile
            );

        file.open(outputFile,
                  std::ios::binary | std::ios::out);

        if (!file)
            throw std::runtime_error(
                "Cannot open output file: " + outputFile
            );

        LOG(info) << "Saving MXCR data to "
                  << outputFile;
    }

    void PostRun() override
    {
        if (file.is_open()) {
            file.flush();

            if (!file)
                LOG(error) << "File flush failed";

            file.close();

            if (file.fail())
                LOG(error) << "File close failed";
        }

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
