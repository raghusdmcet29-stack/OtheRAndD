//
//  GroqAgent.swift
//  FolderWatchAgent
//
//  Created by Anussha on 10/07/26.
//

import Foundation

final class GroqAgent{
    private let apiKey : String
    private let model = "llama-3.3-70b-versatile"
    private let tools : [Tool]
    
    init(key: String, tools: [Tool]) {
        self.apiKey = key
        self.tools = tools
    }
    
    func run(for fileURL:URL)async{
        let prompt = """
        A new file was detected: \(fileURL.path)
        Decide what action to take using the available tools. \
        Categorize by file type if moving (Images, Documents, Installers, Videos, Archives, Other). \
        Only call one tool. If no action is appropriate, respond with text explaining why.
        """
        
        do {
            let response = try await callGroq(userMessage: prompt)
            await handleResponse(response, fileURL: fileURL)
        }catch{
            print("Agent error: \(error.localizedDescription)")
        }
    }
    
    private func callGroq(userMessage: String) async throws -> [String: Any] {
        let url = URL(string: "https://api.groq.com/openai/v1/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let toolDefs = tools.map { tool -> [String: Any] in
            [
                "type": "function",
                "function": [
                    "name": tool.name,
                    "description": tool.description,
                    "parameters": tool.parametersSchema
                ]
            ]
        }
        let body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "user", "content": userMessage]
            ],
            "tools": toolDefs,
            "tool_choice": "auto"
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, _) = try await URLSession.shared.data(for: request)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NSError(domain: "GroqAgent", code: 1, userInfo: [NSLocalizedDescriptionKey: "Bad JSON response"])
        }
        return json
    }
    
    private func handleResponse(_ response: [String: Any], fileURL: URL) async {
        guard let choices = response["choices"] as? [[String: Any]],
              let first = choices.first,
              let message = first["message"] as? [String: Any] else {
            print("Unexpected response shape: \(response)")
            return
        }
        if let toolCalls = message["tool_calls"] as? [[String: Any]] {
            for call in toolCalls {
                guard let function = call["function"] as? [String: Any],
                      let name = function["name"] as? String,
                      let argsString = function["arguments"] as? String,
                      let argsData = argsString.data(using: .utf8),
                      let arguments = try? JSONSerialization.jsonObject(with: argsData) as? [String: Any]  else {
                    print("Malformed tool call: \(call)")
                    continue
                }
                guard let tool = tools.first(where: { $0.name == name }) else {
                    print("Unknown tool requested: \(name)")
                    continue
                }
                let result = tool.execute(arguments: arguments)
                print("Tool '\(name)' result: \(result)")
            }
        }else if let content = message["content"] as? String {
            print("Agent response: \(content)")
        }
    }
}
