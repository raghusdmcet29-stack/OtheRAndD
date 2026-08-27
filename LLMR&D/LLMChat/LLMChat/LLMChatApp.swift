//
//  LLMChatApp.swift
//  LLMChat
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
// MARK: - Anthropic API Models
// ─────────────────────────────────────────

struct AnthropicRequest: Codable {
    let model     : String
    let maxTokens : Int
    let system    : String?
    let messages  : [AnthropicMessage]

    enum CodingKeys: String, CodingKey {
        case model
        case maxTokens = "max_tokens"
        case system
        case messages
    }
}

struct AnthropicMessage: Codable {
    let role    : String
    let content : String
}

struct AnthropicResponse: Codable {
    let content : [AnthropicContent]

    struct AnthropicContent: Codable {
        let type : String
        let text : String
    }
}

// ─────────────────────────────────────────
// MARK: - API Service
// ─────────────────────────────────────────

class AnthropicService {
    static let shared = AnthropicService()
    private init() {}

    // ⚠️ Paste your API key here
    let apiKey = ProcessInfo.processInfo.environment["GROQ_API_KEY"] ?? ""
    private let baseURL = "https://api.anthropic.com/v1/messages"
    private let model   = "claude-sonnet-4-20250514"

    func sendMessage(
        messages     : [AnthropicMessage],
        systemPrompt : String? = nil,
        maxTokens    : Int = 1024,
        completion   : @escaping (Result<String, Error>) -> Void
    ) {
        guard let url = URL(string: baseURL) else {
            completion(.failure(NSError(domain: "Invalid URL", code: -1)))
            return
        }

        let body = AnthropicRequest(
            model     : model,
            maxTokens : maxTokens,
            system    : systemPrompt,
            messages  : messages
        )

        var request        = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey,             forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01",       forHTTPHeaderField: "anthropic-version")

        do {
            request.httpBody = try JSONEncoder().encode(body)
        } catch {
            completion(.failure(error))
            return
        }

        // ── Print exactly what we are sending ──
        if let bodyData = request.httpBody,
           let bodyStr  = String(data: bodyData, encoding: .utf8) {
            print("📤 Sending: \(bodyStr)")
        }

        URLSession.shared.dataTask(with: request) { data, response, error in

            // ── Network error ──
            if let error = error {
                print("🌐 Network error: \(error.localizedDescription)")
                completion(.failure(error))
                return
            }

            // ── HTTP status code ──
            if let http = response as? HTTPURLResponse {
                print("📡 HTTP Status: \(http.statusCode)")
            }

            guard let data = data else {
                print("❌ No data received")
                completion(.failure(NSError(domain: "No data", code: -2)))
                return
            }

            // ── Print raw response ──
            let raw = String(data: data, encoding: .utf8) ?? "unreadable"
            print("📦 Raw response: \(raw)")

            // ── Try to decode ──
            do {
                let decoded = try JSONDecoder().decode(AnthropicResponse.self, from: data)
                let text    = decoded.content.first?.text ?? "No response"
                print("✅ Success: \(text.prefix(100))")
                completion(.success(text))
            } catch {
                print("❌ Decode error: \(error)")

                // Try to read API error message
                if let apiError = try? JSONDecoder().decode(APIErrorResponse.self, from: data) {
                    completion(.failure(NSError(
                        domain : apiError.error.message,
                        code   : -3
                    )))
                } else {
                    completion(.failure(error))
                }
            }
        }.resume()
    }
}

// ── API Error Response ──
struct APIErrorResponse: Codable {
    let type  : String
    let error : APIErrorDetail

    struct APIErrorDetail: Codable {
        let type    : String
        let message : String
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

        // Add user message immediately
        messages.append(Message(role: .user, content: trimmed))
        isLoading    = true
        errorMessage = nil

        // Build conversation history
        let apiMessages = messages.map {
            AnthropicMessage(role: $0.role.rawValue, content: $0.content)
        }

        // Call API
        AnthropicService.shared.sendMessage(
            messages     : apiMessages,
            systemPrompt : systemPrompt
        ) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.isLoading = false
                switch result {
                case .success(let text):
                    self.messages.append(Message(role: .assistant, content: text))
                case .failure(let error):
                    self.errorMessage = error.localizedDescription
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
// MARK: - Message Bubble View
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
// MARK: - Chat View
// ─────────────────────────────────────────

struct ContentView: View {
    @StateObject private var viewModel = ChatViewModel()
    @State private var inputText       = ""

    var body: some View {
        VStack(spacing: 0) {

            // MARK: Header
            HStack {
                Text("🤖 LLM Chat")
                    .font(.title3)
                    .bold()
                Spacer()
                Button("Clear") {
                    viewModel.clearChat()
                }
                .foregroundColor(.red)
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
                                Text("Claude is thinking…")
                                    .foregroundColor(.secondary)
                                    .font(.caption)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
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

            // MARK: Error
            if let error = viewModel.errorMessage {
                Text("⚠️ \(error)")
                    .font(.caption)
                    .foregroundColor(.white)
                    .padding(8)
                    .frame(maxWidth: .infinity)
                    .background(Color.red)
            }

            Divider()

            // MARK: Input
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
