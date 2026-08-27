//
//  main.cpp
//  MiniTCPServer
//
//  Created by Anussha on 29/04/26.
//

#include <iostream>
#include <sys/socket.h>
#include <netinet/in.h>
#include <unistd.h>
#include <cstring>

int main(int argc, const char * argv[]) {
    
    int server_fd,client_fd;
    sockaddr_in address;
    int opt=1 ;
    socklen_t addrlen = sizeof(address);
    char buffer[1024] = {0};
    
    // create socket
    server_fd = socket(AF_INET, SOCK_STREAM, 0);
    
    if(server_fd == 0){
        std::cerr << "Socket failed\n";
        return 1;
    }
    
    // 2. attach socket
    
    setsockopt(server_fd, SOL_SOCKET, SO_REUSEADDR, &opt, sizeof(opt));
    
    address.sin_family = AF_INET ;
    address.sin_addr.s_addr = INADDR_ANY;
    address.sin_port = htons(8080);
    
    
    // 3. Bind
    
    bind(server_fd, (struct sockaddr*)&address, sizeof(address));
    
    // 4. listen
    
    listen(server_fd, 3);
    
    std::cout << "Server running on port 8080..\n";
    
    //5 accept connection
    
    client_fd = accept(server_fd, (struct sockaddr*)&address, &addrlen);
    
    std::cout << "client connected";
    
    //6 read message
    read(client_fd, buffer, 1024);
    std::cout<<"client says:" <<buffer<<std::endl;
    
    // 7. send response
    
    const char* reply = "Hello from c++ server";
    send(client_fd, reply, strlen(reply), 0);
    
    //8. close
    close(client_fd);
    close(server_fd);
    return 0;
  
}
