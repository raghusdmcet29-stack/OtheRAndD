//
//  main.swift
//  CodeReviewerCLI
//
//  Created by Anussha on 27/05/26.
//


import Foundation

let apiKey = ProcessInfo.processInfo.environment["GROQ_API_KEY"] ?? ""
let model  = "llama-3.3-70b-versatile"

// MARK: - Read code input

func readFromFile(_ path: String) -> String? {
    let url = URL(fileURLWithPath: path)
    return try? String(contentsOf: url, encoding: .utf8)
}

func readFromStdin() -> String {
    print("Paste your code (type END on a new line to submit):")
    var lines: [String] = []
    while let line = readLine() {
        if line == "END" { break }
        lines.append(line)
    }
    return lines.joined(separator: "\n")
}

// MARK: - Groq API

func reviewCode(_ code: String) async {
    let systemPrompt = """
    You are an expert code reviewer. When given code, you:
    1. Identify bugs or potential crashes
    2. Point out security issues
    3. Suggest improvements for readability and performance
    4. Comment on code style and best practices
    Be concise, structured, and use numbered points.
    """

    let body: [String: Any] = [
        "model": model,
        "messages": [
            ["role": "system", "content": systemPrompt],
            ["role": "user",   "content": "Review this code:\n\n```\n\(code)\n```"]
        ],
        "max_tokens": 1024
    ]

    guard let url = URL(string: "https://api.groq.com/openai/v1/chat/completions"),
          let httpBody = try? JSONSerialization.data(withJSONObject: body) else {
        print("❌ Error: failed to build request")
        exit(1)
    }

    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
    request.setValue("application/json",  forHTTPHeaderField: "Content-Type")
    request.httpBody = httpBody
    request.timeoutInterval = 30

    print("\n⏳ Reviewing...\n")

    do {
        let (data, response) = try await URLSession.shared.data(for: request)

        // HTTP status check
        if let httpResponse = response as? HTTPURLResponse,
           httpResponse.statusCode != 200 {
            print("❌ Error: server returned status \(httpResponse.statusCode)")
            if let raw = String(data: data, encoding: .utf8) {
                print("Server said: \(raw)")
            }
            exit(1)
        }

        guard let json    = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let choices = json["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String else {
            print("❌ Error: unexpected or malformed response")
            if let raw = String(data: data, encoding: .utf8) {
                print("Raw response: \(raw)")
            }
            exit(1)
        }

        print("✅ Review complete\n")
        print(content)
        exit(0)

    } catch {
        if (error as NSError).code == NSURLErrorTimedOut {
            print("❌ Error: request timed out after 30 seconds")
        } else {
            print("❌ Error: \(error.localizedDescription)")
        }
        exit(1)
    }
}

// MARK: - Entry point

let args = CommandLine.arguments
let code: String

if args.count > 1 {
    let path = args[1]
    guard let fileCode = readFromFile(path) else {
        print("❌ Error: could not read file at \(path)")
        exit(1)
    }
    print("📂 Reviewing \(path)...\n")
    code = fileCode
} else {
    code = readFromStdin()
}

guard !code.trimmingCharacters(in: .whitespaces).isEmpty else {
    print("❌ Error: no code provided")
    exit(1)
}

Task {
    await reviewCode(code)
}

RunLoop.main.run()

