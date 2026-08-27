//
//  main.swift
//  ClassifyServer
//
//  Created by Anussha on 06/07/26.
//

import Foundation
import Network

struct GroqMessage: Codable {
    let role: String
    let content: String
}

struct GroqRequestBody: Codable {
    let model: String
    let messages: [GroqMessage]
    let max_tokens: Int
}

struct GroqChoice: Codable {
    let message: GroqMessage
}

struct GroqResponse: Codable {
    let choices: [GroqChoice]
}
// when no internet use like normal server not as llam
func keywordClassify(text: String, filename: String) -> String {
    let lower = (text + filename).lowercased()
    if lower.contains("total") || lower.contains("$") || lower.contains("receipt") {
        return "Receipts"
    }
    if lower.contains("func") || lower.contains("swift") || lower.contains("error")
        || lower.contains("xcode") || lower.contains("terminal") || lower.contains("git")
        || lower.contains("import") || lower.contains("class") {
        return "Code"
    }
    if lower.contains("message") || lower.contains("chat") || lower.contains("whatsapp")
        || lower.contains("imessage") || lower.contains("typing") || lower.contains("online") {
        return "Chats"
    }
    if lower.contains("page") || lower.contains("doc") || lower.contains("pdf")
        || lower.contains("report") || lower.contains("agreement") || lower.contains("resume") {
        return "Docs"
    }
    return "Misc"
}

func classifyText(text: String, filename: String) async -> String {
    let validCategories = ["Code", "Receipts", "Docs", "Chats", "Misc"]
    let groqKey = ProcessInfo.processInfo.environment["GROQ_API_KEY"] ?? ""
    let prompt = """
    Classify this screenshot's OCR text into exactly one category: \(validCategories.joined(separator: ", ")).
    Reply with ONLY the category word, nothing else.

    Filename: \(filename)
    OCR text:
    \(text.prefix(1500))
    """

    let body = GroqRequestBody(
        model: "llama-3.3-70b-versatile",
        messages: [GroqMessage(role: "user", content: prompt)],
        max_tokens: 10
    )

    guard let bodyData = try? JSONEncoder().encode(body),
          let url = URL(string: "https://api.groq.com/openai/v1/chat/completions") else {
        return keywordClassify(text: text, filename: filename)
    }

    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("Bearer \(groqKey)", forHTTPHeaderField: "Authorization")
    request.timeoutInterval = 30
    request.httpBody = bodyData

    do {
        let (data, _) = try await URLSession.shared.data(for: request)
        let decoded = try JSONDecoder().decode(GroqResponse.self, from: data)
        let category = decoded.choices.first?.message.content.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Misc"
        return validCategories.contains(category) ? category : keywordClassify(text: text, filename: filename)
    } catch {
        print("Groq call failed (\(error.localizedDescription)). Falling back to keyword classifier.")
        return keywordClassify(text: text, filename: filename)
    }
}

func parseRequest(_ data: Data) -> (path: String, body: String)? {
    guard let raw = String(data: data, encoding: .utf8) else { return nil }
    let parts = raw.components(separatedBy: "\r\n\r\n")
    guard parts.count >= 2 else { return nil }

    let headerLines = parts[0].components(separatedBy: "\r\n")
    guard let requestLine = headerLines.first else { return nil }
    let requestParts = requestLine.components(separatedBy: " ")
    guard requestParts.count >= 2 else { return nil }

    return (path: requestParts[1], body: parts[1])
}

func handleConnection(_ connection: NWConnection) {
    connection.start(queue: .main)

    connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, _, error in
        guard let data = data, error == nil, let parsed = parseRequest(data) else {
            connection.cancel()
            return
        }

        Task {
            var responseBody = "{\"category\":\"Misc\"}"

            if parsed.path == "/classify",
               let bodyData = parsed.body.data(using: .utf8),
               let json = try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any],
               let text = json["text"] as? String,
               let filename = json["filename"] as? String {

                let category = await classifyText(text: text, filename: filename)
                responseBody = "{\"category\":\"\(category)\"}"
                print("Classified \(filename) -> \(category)")
            }

            let response = "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: \(responseBody.utf8.count)\r\nConnection: close\r\n\r\n\(responseBody)"

            connection.send(content: response.data(using: .utf8), completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }
}

let listener = try! NWListener(using: .tcp, on: 8080)
listener.newConnectionHandler = { connection in
    handleConnection(connection)
}
listener.start(queue: .main)
print("ClassifyServer listening on http://127.0.0.1:8080")

RunLoop.main.run()
