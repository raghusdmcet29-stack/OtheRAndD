//
//  OllamaClient.swift
//  Regex Generator
//
//  Created by Anussha on 02/07/26.
//

import Foundation

struct OllamaError : LocalizedError{
    let message: String
    var errorDescription: String? {message}
}

struct OllamaClient{
    static func generateRegex(description: String) async throws -> String {
        let url = URL(string: "http://127.0.0.1:11434/v1/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 120

        let systemPrompt = """
        You are a regex generator. Given a plain-English description, respond with:
        1. The regex pattern only, on the first line, wrapped in backticks.
        2. A one-sentence explanation on the second line.
        No other text.
        """

        let body: [String: Any] = [
            "model": "llama3.2:3b",
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": description]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        print("Sending request to Ollama...")
        let (data, response) = try await URLSession.shared.data(for: request)

        if let httpResponse = response as? HTTPURLResponse {
            print("HTTP status: \(httpResponse.statusCode)")
        }

        let rawString = String(data: data, encoding: .utf8) ?? "unreadable"
        print("Raw response: \(rawString)")

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw OllamaError(message: "Failed to parse Ollama response")
        }
        return content
    }
}
