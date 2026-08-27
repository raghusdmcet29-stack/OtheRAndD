//
//  main.swift
//  LocalLLMServer
//
//  Created by Anussha on 06/07/26.
//


import Foundation
import Network
///Volumes/Data/SwiftR&D/GrooqAgents/LocalLLMServer/tinyllama-1.1b-q4.gguf
let modelPath = "/Volumes/Data/SwiftR&D/llama.cpp/models/llama-3.2-3b-instruct-q4_k_m.gguf"

guard LlamaBridge.loadModel(atPath: modelPath) else {
    fatalError("Could not load model")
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

        var responseBody = "{\"category\":\"Misc\"}"

        if parsed.path == "/classify",
           let bodyData = parsed.body.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any],
           let text = json["text"] as? String,
           let filename = json["filename"] as? String {

            let prompt = "Classify this as exactly one word — Code, Receipts, Docs, Chats, or Misc: \(text.prefix(300)) \(filename)\nCategory:"
            let raw = LlamaBridge.runInference(prompt, maxTokens: 10) ?? "Misc"
            let firstWord = raw
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .split(separator: "\n")[0]
                .split(separator: " ")[0]
                .description

            let validCategories = ["Code", "Receipts", "Docs", "Chats", "Misc"]
            let category = validCategories.first { firstWord.contains($0) } ?? "Misc"

            responseBody = "{\"category\":\"\(category)\"}"
            print("Classified \(filename) -> \(category) (raw: \(raw))")
        }

        let response = "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: \(responseBody.utf8.count)\r\nConnection: close\r\n\r\n\(responseBody)"

        connection.send(content: response.data(using: .utf8), completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
}

let listener = try! NWListener(using: .tcp, on: 8081)
listener.newConnectionHandler = { connection in
    handleConnection(connection)
}
listener.start(queue: .main)
print("LocalLLMServer listening on http://127.0.0.1:8081")

RunLoop.main.run()
