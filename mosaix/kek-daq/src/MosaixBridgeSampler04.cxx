#include <fairmq/Device.h>
#include <fairmq/runDevice.h>

#include <arpa/inet.h>
#include <sys/socket.h>
#include <poll.h>
#include <unistd.h>

#include <cstdint>
#include <cstring>
#include <cerrno>
#include <iostream>
#include <memory>
#include <string>
#include <stdexcept>
#include <array>
#include <fcntl.h>
#include <iomanip>
#include <sstream>
#include <system_error>

namespace bpo = boost::program_options;

class MosaixBridgeSampler : public fair::mq::Device
{
private:
    int raw = -1;
    std::string path;
    uint64_t written = 0;
    void Save(const uint8_t* ptr, size_t size)
    {
        while (size) {
            auto count = write(raw,ptr,size);
            if (count<0 && errno==EINTR) continue;
            if (count<=0) throw std::system_error(count<0?errno:EIO,std::generic_category(),path);
            ptr+=count;
            size-=count;
            written+=count;
        }
    }
    int dataSocket = -1;
    int listenSocket = -1;

    std::string mode;
    std::string ip;
    std::string outChannel;

    int port = 18888;
    uint64_t totalBytes = 0;
    uint64_t totalMessages = 0;

    static constexpr size_t BufferSize = 65536;

    void CloseSocket(int& fd)
    {
        if (fd >= 0) {
            close(fd);
            fd = -1;
        }
    }

protected:
    void InitTask() override
    {
        mode = fConfig->GetProperty<std::string>("tcp-mode");
        ip = fConfig->GetProperty<std::string>("tcp-ip");
        port = fConfig->GetProperty<int>("tcp-port");
        outChannel =
            fConfig->GetProperty<std::string>("out-chan-name");

        if (mode != "server" && mode != "client")
            throw std::runtime_error("Invalid TCP mode");

        if (port < 1 || port > 65535)
            throw std::runtime_error("Invalid TCP port");
    }

    void PreRun() override
    {
        totalBytes = 0;
        totalMessages = 0;

        const auto dir=fConfig->GetProperty<std::string>("mxcr-dir");
        const auto run=fConfig->GetProperty<std::string>("run_number");
        if(dir.empty() || run.empty() || run.find_first_not_of("0123456789")!=std::string::npos ||
           std::stoll(run)<1 || raw!=-1) throw std::runtime_error("invalid MXCR destination or Run");
        std::ostringstream name;
        name<<dir<<"/run"<<std::setw(6)<<std::setfill('0')<<std::stoll(run)<<".mxcr";
        path=name.str();
        written=0;
        raw=open(path.c_str(),O_WRONLY|O_CREAT|O_EXCL|O_CLOEXEC,0640);
        if(raw<0) throw std::system_error(errno,std::generic_category(),path);
        LOG(info)<<"Saving MXCR data to "<<path;
        sockaddr_in addr{};
        addr.sin_family = AF_INET;
        addr.sin_port = htons(port);

        if (inet_pton(AF_INET, ip.c_str(), &addr.sin_addr) != 1)
            throw std::runtime_error("Invalid IPv4 address");

        if (mode == "server") {
            listenSocket = socket(AF_INET, SOCK_STREAM | SOCK_NONBLOCK, 0);

            if (listenSocket < 0)
                throw std::runtime_error("socket failed");

            int flag = 1;
            setsockopt(listenSocket, SOL_SOCKET,
                       SO_REUSEADDR, &flag, sizeof(flag));

            if (bind(listenSocket,
                     reinterpret_cast<sockaddr*>(&addr),
                     sizeof(addr)) < 0) {
                CloseSocket(listenSocket);
                throw std::runtime_error("bind failed");
            }

            if (listen(listenSocket, 1) < 0) {
                CloseSocket(listenSocket);
                throw std::runtime_error("listen failed");
            }

            LOG(info) << "TCP Server listening on "
                      << ip << ":" << port;
        }
        else {
            dataSocket = socket(AF_INET, SOCK_STREAM, 0);

            if (dataSocket < 0)
                throw std::runtime_error("socket failed");

            if (connect(dataSocket,
                        reinterpret_cast<sockaddr*>(&addr),
                        sizeof(addr)) < 0) {
                CloseSocket(dataSocket);
                throw std::runtime_error("connect failed");
            }

            LOG(info) << "TCP Client connected to "
                      << ip << ":" << port;
        }
    }

    bool ConditionalRun() override
    {
        if (NewStatePending())
            return false;

        if (dataSocket < 0 && mode == "server") {
            pollfd pfd{listenSocket, POLLIN, 0};

            int status = poll(&pfd, 1, 50);

            if (status < 0)
                return errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK;

            if (status == 0)
                return true;

            dataSocket = accept4(listenSocket, nullptr, nullptr, SOCK_NONBLOCK);

            if (dataSocket < 0)
                return errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK;

            LOG(info) << "TCP connection accepted";
        }

        if (dataSocket < 0)
            return false;

        pollfd pfd{dataSocket, POLLIN, 0};

        int status = poll(&pfd, 1, 50);

        if (status < 0)
            return errno == EINTR || errno == EAGAIN || errno == EWOULDBLOCK;

        if (status == 0)
            return true;

        std::array<uint8_t, BufferSize> buffer;

        ssize_t n = recv(dataSocket,
                         buffer.data(),
                         buffer.size(),
                         MSG_DONTWAIT);

        if (n == 0) {
            LOG(info) << "TCP peer disconnected";
            CloseSocket(dataSocket);
            return false;
        }

        if (n < 0) {
            if (errno == EINTR ||
                errno == EAGAIN ||
                errno == EWOULDBLOCK)
                return true;

            LOG(error) << "TCP recv failed: "
                       << strerror(errno);

            return false;
        }

        Save(buffer.data(),static_cast<size_t>(n));
        auto msg = NewMessage(static_cast<size_t>(n));

        std::memcpy(msg->GetData(),
                    buffer.data(),
                    static_cast<size_t>(n));

        if (Send(msg, outChannel) < 0) {
            LOG(error) << "FairMQ Send failed; "
                       << "stream may be incomplete";
            return false;
        }

        totalBytes += static_cast<uint64_t>(n);
        ++totalMessages;

        if (totalMessages == 1 ||
            totalMessages % 100 == 0) {
            LOG(info) << "CNS Bridge bytes forwarded: "
                      << totalBytes
                      << " messages: " << totalMessages;
        }

        return true;
    }

    void PostRun() override
    {
        CloseSocket(dataSocket);
        CloseSocket(listenSocket);

        int failure=fdatasync(raw)<0 ? errno : 0;
        if(close(raw)<0 && !failure) failure=errno;
        raw=-1;
        if(failure) throw std::system_error(failure,std::generic_category(),path);
        LOG(info)<<"MXCR closed "<<path<<" saved="<<written<<" forwarded="<<totalBytes;
        LOG(info) << "Total CNS Bridge bytes forwarded: "
                  << totalBytes;

        LOG(info) << "Total FairMQ messages: "
                  << totalMessages;
    }
};

void addCustomOptions(bpo::options_description& options)
{
    options.add_options()
        ("mxcr-dir",bpo::value<std::string>()->required(),"exclusive raw output folder")
        ("tcp-mode",
         bpo::value<std::string>()->default_value("server"),
         "TCP mode: server or client")

        ("tcp-ip",
         bpo::value<std::string>()->default_value("127.0.0.1"),
         "TCP IPv4 address")

        ("tcp-port",
         bpo::value<int>()->default_value(18888),
         "TCP port")

        ("out-chan-name",
         bpo::value<std::string>()->default_value("out"),
         "FairMQ output channel");
}

std::unique_ptr<fair::mq::Device>
getDevice(FairMQProgOptions&)
{
    return std::make_unique<MosaixBridgeSampler>();
}
