//
//  ContentView.swift
//  GroqChat
//
//  Created by Anussha on 27/05/26.
//

import SwiftUI

struct Message: Identifiable {
    let id = UUID()
    let role: String
    let content: String
}

struct ContentView: View {
    @State private var messages: [Message] = []
    @State private var inputText: String = ""
    @State private var isLoading: Bool = false
    
    let apiKey = ProcessInfo.processInfo.environment["GROQ_API_KEY"] ?? ""
    let model = "llama-3.3-70b-versatile"
    
    var body: some View {
        VStack {
            // Chat messages
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(messages) { message in
                            HStack(alignment: .top) {
                                if message.role == "user" {
                                    Spacer()
                                    Text(message.content)
                                        .padding(10)
                                        .background(Color.blue)
                                        .foregroundColor(.white)
                                        .cornerRadius(12)
                                        .frame(maxWidth: 400, alignment: .trailing)
                                } else {
                                    Text(message.content)
                                        .padding(10)
                                        .background(Color(.systemGray))
                                        .foregroundColor(.white)
                                        .cornerRadius(12)
                                        .frame(maxWidth: 400, alignment: .leading)
                                    Spacer()
                                }
                            }
                            .id(message.id)
                        }
                    }
                    .padding()
                }
                .onChange(of: messages.count) { _ in
                    if let last = messages.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
            
            if isLoading {
                HStack {
                    ProgressView()
                    Text("Thinking...")
                        .foregroundColor(.gray)
                }
                .padding(.horizontal)
            }
            
            // Input bar
            HStack {
                TextField("Type a message...", text: $inputText)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .onSubmit { sendMessage() }
                
                Button("Send") {
                    sendMessage()
                }
                .disabled(inputText.trimmingCharacters(in: .whitespaces).isEmpty || isLoading)
            }
            .padding()
        }
        .frame(minWidth: 500, minHeight: 400)
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button("Clear") {
                    messages = []
                }
            }
        }
    }
    
    func sendMessage() {
        let text = inputText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        
        messages.append(Message(role: "user", content: text))
        inputText = ""
        isLoading = true
        
        Task {
            await callGroq()
        }
    }
    
    func callGroq() async {
        let url = URL(string: "https://api.groq.com/openai/v1/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let history = messages.map { ["role": $0.role, "content": $0.content] }
        
        let body: [String: Any] = [
            "model": model,
            "messages": history,
            "max_tokens": 1024
        ]
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, _) = try await URLSession.shared.data(for: request)
           // print(String(data: data, encoding: .utf8) ?? "no data")
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let choices = json?["choices"] as? [[String: Any]]
            //print(choices ?? "Not got")
            let message = choices?.first?["message"] as? [String: Any]
            let content = message?["content"] as? String ?? "No response"
            print(content)
            await MainActor.run {
                messages.append(Message(role: "assistant", content: content))
                isLoading = false
            }
        } catch {
            await MainActor.run {
                messages.append(Message(role: "assistant", content: "Error: \(error.localizedDescription)"))
                isLoading = false
            }
        }
    }
}
