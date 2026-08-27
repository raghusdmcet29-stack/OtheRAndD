//
//  main.cpp
//  MiniTCPServerWithMultiClient
//
//  Created by Anussha on 29/04/26.
//

#include <iostream>
#include <thread>
#include <vector>
#include <sys/socket.h>
#include <netinet/in.h>
#include <unistd.h>
#include <cstring>

void handleClient(int clientSocket, int clientId) {
    char buffer[1024] = {0};

    std::cout << "[Client " << clientId << "] connected\n";

    while (true) {
        memset(buffer, 0, sizeof(buffer));

        int bytes = (int)read(clientSocket, buffer, 1024);

        if (bytes <= 0) {
            std::cout << "[Client " << clientId << "] disconnected\n";
            break;
        }

        std::cout << "[Client " << clientId << "]: " << buffer << std::endl;

        std::string reply = "Server got: ";
        reply += buffer;

        send(clientSocket, reply.c_str(), reply.size(), 0);
    }

    close(clientSocket);
}

int main() {
    int server_fd, client_fd;
    sockaddr_in address;
    socklen_t addrlen = sizeof(address);

    int clientCount = 0;

    // 1. Create socket
    server_fd = socket(AF_INET, SOCK_STREAM, 0);

    if (server_fd == -1) {
        std::cerr << "Socket creation failed\n";
        return 1;
    }

    // 2. Bind settings
    address.sin_family = AF_INET;
    address.sin_addr.s_addr = INADDR_ANY;
    address.sin_port = htons(8080);

    // 3. Bind
    bind(server_fd, (struct sockaddr*)&address, sizeof(address));

    // 4. Listen
    listen(server_fd, 10);

    std::cout << "🚀 Multi-client server running on port 8080...\n";

    // 5. Accept loop
    while (true) {
        client_fd = accept(server_fd, (struct sockaddr*)&address, &addrlen);

        if (client_fd < 0) {
            std::cerr << "Accept failed\n";
            continue;
        }

        clientCount++;

        // Spawn thread for each client
        std::thread t(handleClient, client_fd, clientCount);
        t.detach(); // allow independent execution
    }

    close(server_fd);
    return 0;
}
