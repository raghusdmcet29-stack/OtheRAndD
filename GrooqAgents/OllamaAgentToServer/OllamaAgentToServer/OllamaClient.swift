//
//  OllamaClient.swift
//  OllamaAgentToServer
//
//  Created by Anussha on 02/07/26.
//

import Foundation

func callOllama(messages:[[String:Any]],tools:[[String:Any]]) async throws -> [String: Any]{
   // let url = URL(string: "http://localhost:11434/v1/chat/completions")!
    let url = URL(string: "http://127.0.0.1:11434/v1/chat/completions")!
    var request = URLRequest(url: url)
    request.httpMethod = "POST"
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.timeoutInterval = 120
    
    let body :[String:Any] = [
        "model":"llama3.2:3b",
        "messages":messages,
        "tools":tools
    ]
    
    request.httpBody = try JSONSerialization.data(withJSONObject: body)
    
    print("Request to Ollama:")
    if let jsonData = try? JSONSerialization.data(withJSONObject: body, options: .prettyPrinted),
           let jsonString = String(data: jsonData, encoding: .utf8) {
            print(jsonString)
        }
    let (data,_) = try await URLSession.shared.data(for: request)
    guard let json = try?JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        throw NSError(domain: "Ollama", code: 0, userInfo: [NSLocalizedDescriptionKey: "Failed to parse response"])
    }
    return json
}
