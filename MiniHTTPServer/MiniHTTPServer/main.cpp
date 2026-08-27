//
//  main.cpp
//  MiniHTTPServer
//
//  Created by Anussha on 29/04/26.
//

#include <iostream>
#include <string>
#include <sys/socket.h>
#include <netinet/in.h>
#include <unistd.h>
#include <cstring>

class MiniHTTP {
public:
    explicit MiniHTTP(int port) : port_(port), server_fd_(-1) {}

    ~MiniHTTP() {
        if (server_fd_ != -1) close(server_fd_);
    }

    bool start() {
        server_fd_ = socket(AF_INET, SOCK_STREAM, 0);
        if (server_fd_ == -1) {
            std::cerr << "Socket creation failed\n";
            return false;
        }

        int opt = 1;
        setsockopt(server_fd_, SOL_SOCKET, SO_REUSEADDR, &opt, sizeof(opt));

        sockaddr_in address{};
        address.sin_family = AF_INET;
        address.sin_addr.s_addr = INADDR_ANY;
        address.sin_port = htons(port_);

        if (bind(server_fd_, (struct sockaddr*)&address, sizeof(address)) == -1) {
            std::cerr << "Bind failed\n";
            return false;
        }

        if (listen(server_fd_, 10) == -1) {
            std::cerr << "Listen failed\n";
            return false;
        }

        std::cout << "🌐 Mini backend running on http://localhost:" << port_ << "\n";
        return true;
    }

    void run() {
        while (true) {
            int client_fd = accept(server_fd_, nullptr, nullptr);
            if (client_fd == -1) {
                std::cerr << "Accept failed\n";
                continue;
            }
            handle(client_fd);
        }
    }

private:
    int port_;
    int server_fd_;

    void handle(int client_fd) {
        char buffer[4096] = {0};
        ssize_t bytes = read(client_fd, buffer, sizeof(buffer) - 1);
        
        std::cout << "=== Got connection, bytes read: " << bytes << " ===\n";
        
        if (bytes > 0) {
            buffer[bytes] = '\0';
            std::cout << "Request:\n" << buffer << "\n";
            std::cout << std::flush;

            const std::string body = "Hello from C++ backend";
            std::string response =
                "HTTP/1.1 200 OK\r\n"
                "Content-Type: text/plain\r\n"
                "Content-Length: " + std::to_string(body.size()) + "\r\n"
                "Connection: close\r\n"
                "\r\n" + body;

            ssize_t sent = send(client_fd, response.c_str(), response.size(), 0);
            std::cout << "=== Sent " << sent << " of " << response.size() << " bytes ===\n";
            std::cout << std::flush;
        } else {
            std::cout << "=== No bytes read, errno: " << errno << " ===\n";
        }

        shutdown(client_fd, SHUT_WR);
        usleep(100000);
        close(client_fd);
    }
};

int main() {
    MiniHTTP server(8080);
    if (!server.start()) return 1;
    server.run();
    return 0;
}
