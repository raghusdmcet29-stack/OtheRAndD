//
//  LLMGrookChatApp.swift
//  LLMGrookChat
//
//  Created by Anussha on 01/05/26.
//

import SwiftUI
import Combine

// ─────────────────────────────────────────
// MARK: - Models
// ─────────────────────────────────────────

enum MessageRole: String, Codable {
    case user      = "user"
    case assistant = "assistant"
}

struct Message: Identifiable, Equatable {
    let id      = UUID()
    let role    : MessageRole
    let content : String
    var isUser  : Bool { role == .user }
}

// ─────────────────────────────────────────
// MARK: - Groq API Models
// ─────────────────────────────────────────

struct GroqRequest: Codable {
    let model       : String
    let messages    : [GroqMessage]
    let temperature : Double
    let maxTokens   : Int

    enum CodingKeys: String, CodingKey {
        case model, messages, temperature
        case maxTokens = "max_tokens"
    }
}

struct GroqMessage: Codable {
    let role    : String
    let content : String
}

struct GroqResponse: Codable {
    let choices : [GroqChoice]

    struct GroqChoice: Codable {
        let message : GroqMessage
    }
}

// ─────────────────────────────────────────
// MARK: - Groq Service
// ─────────────────────────────────────────

class GroqService {
    static let shared = GroqService()
    private init() {}

    // ⚠️ Paste your Groq API key here
    let apiKey = ProcessInfo.processInfo.environment["GROQ_API_KEY"] ?? ""
    private let baseURL = "https://api.groq.com/openai/v1/chat/completions"
    private let model   = "llama-3.3-70b-versatile"  // free & very powerful

    func sendMessage(
        messages     : [GroqMessage],
        completion   : @escaping (Result<String, Error>) -> Void
    ) {
        guard let url = URL(string: baseURL) else {
            completion(.failure(NSError(domain: "Invalid URL", code: -1)))
            return
        }

        let body = GroqRequest(
            model       : model,
            messages    : messages,
            temperature : 0.7,
            maxTokens   : 1024
        )

        var request        = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json",  forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)",  forHTTPHeaderField: "Authorization")
        request.timeoutInterval = 30

        do {
            request.httpBody = try JSONEncoder().encode(body)
        } catch {
            completion(.failure(error))
            return
        }

        print("📤 Sending to Groq...")

        URLSession.shared.dataTask(with: request) { data, response, error in

            if let error = error {
                print("🌐 Network error: \(error.localizedDescription)")
                completion(.failure(error))
                return
            }

            if let http = response as? HTTPURLResponse {
                print("📡 HTTP Status: \(http.statusCode)")
            }

            guard let data = data else {
                print("❌ No data received")
                completion(.failure(NSError(domain: "No data", code: -2)))
                return
            }

            let raw = String(data: data, encoding: .utf8) ?? "unreadable"
            print("📦 Raw response: \(raw.prefix(300))")

            do {
                let decoded = try JSONDecoder().decode(GroqResponse.self, from: data)
                let text    = decoded.choices.first?.message.content ?? "No response"
                print("✅ Success!")
                completion(.success(text))
            } catch {
                print("❌ Decode error: \(error)")
                completion(.failure(error))
            }
        }.resume()
    }
}

// ─────────────────────────────────────────
// MARK: - ViewModel
// ─────────────────────────────────────────

class ChatViewModel: ObservableObject {
    @Published var messages     : [Message] = []
    @Published var isLoading    : Bool      = false
    @Published var errorMessage : String?   = nil

    private let systemPrompt = "You are a helpful assistant."

    func sendMessage(_ userText: String) {
        let trimmed = userText.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }

        messages.append(Message(role: .user, content: trimmed))
        isLoading    = true
        errorMessage = nil

        // Build conversation history
        var apiMessages = [GroqMessage]()

        // System prompt first
        apiMessages.append(GroqMessage(role: "system", content: systemPrompt))

        // Full conversation history
        apiMessages += messages.map {
            GroqMessage(role: $0.role.rawValue, content: $0.content)
        }

        GroqService.shared.sendMessage(messages: apiMessages) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isLoading = false
                switch result {
                case .success(let text):
                    self.messages.append(Message(role: .assistant, content: text))
                case .failure(let error):
                    self.errorMessage = "❌ \(error.localizedDescription)"
                }
            }
        }
    }

    func clearChat() {
        messages.removeAll()
        errorMessage = nil
    }
}

// ─────────────────────────────────────────
// MARK: - Message Bubble
// ─────────────────────────────────────────

struct MessageBubbleView: View {
    let message: Message

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            if message.isUser {
                Spacer()
                Text(message.content)
                    .padding(10)
                    .background(Color.blue.opacity(0.2))
                    .cornerRadius(12)
                Text("👤")
            } else {
                Text("🤖")
                Text(message.content)
                    .padding(10)
                    .background(Color.gray.opacity(0.15))
                    .cornerRadius(12)
                Spacer()
            }
        }
        .padding(.horizontal)
    }
}

// ─────────────────────────────────────────
// MARK: - Content View
// ─────────────────────────────────────────

struct ContentView: View {
    @StateObject private var viewModel = ChatViewModel()
    @State private var inputText       = ""

    var body: some View {
        VStack(spacing: 0) {

            // MARK: Header
            HStack {
                Text("⚡️ LLM Chat — Llama 3.3")
                    .font(.title3)
                    .bold()
                Spacer()
                Text("\(viewModel.messages.count) messages")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Button("Clear") {
                    viewModel.clearChat()
                }
                .foregroundColor(.red)
                .padding(.leading, 8)
            }
            .padding()
            .background(Color(NSColor.windowBackgroundColor))

            Divider()

            // MARK: Messages
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(viewModel.messages) { message in
                            MessageBubbleView(message: message)
                                .id(message.id)
                        }
                        if viewModel.isLoading {
                            HStack {
                                ProgressView()
                                Text("Thinking…")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .id("loader")
                        }
                    }
                    .padding(.vertical)
                }
                .onChange(of: viewModel.messages.count) { _ in
                    if let last = viewModel.messages.last {
                        withAnimation {
                            proxy.scrollTo(last.id, anchor: .bottom)
                        }
                    }
                }
            }

            // MARK: Error Banner
            if let error = viewModel.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundColor(.white)
                    .padding(8)
                    .frame(maxWidth: .infinity)
                    .background(Color.red)
            }

            Divider()

            // MARK: Input Bar
            HStack(alignment: .bottom, spacing: 10) {
                TextEditor(text: $inputText)
                    .font(.body)
                    .frame(minHeight: 36, maxHeight: 100)
                    .padding(4)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.gray.opacity(0.4))
                    )

                Button {
                    let text  = inputText
                    inputText = ""
                    viewModel.sendMessage(text)
                } label: {
                    Image(systemName: "paperplane.fill")
                        .font(.title3)
                        .padding(8)
                }
                .buttonStyle(.borderedProminent)
                .disabled(
                    inputText.trimmingCharacters(in: .whitespaces).isEmpty
                    || viewModel.isLoading
                )
            }
            .padding()
        }
        .frame(minWidth: 600, minHeight: 500)
    }
}

// ─────────────────────────────────────────
// MARK: - App Entry Point
// ─────────────────────────────────────────

@main
struct LLMChatApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
