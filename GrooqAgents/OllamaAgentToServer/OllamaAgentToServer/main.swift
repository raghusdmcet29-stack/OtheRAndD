//
//  main.swift
//  OllamaAgentToServer
//
//  Created by Anussha on 02/07/26.
//

import Foundation

let tools: [[String: Any]] = [
    [
        "type": "function",
        "function": [
            "name": "move_file",
            "description": "Move a file to a destination folder",
            "parameters": [
                "type": "object",
                "properties": [
                    "sourcePath": ["type": "string"],
                    "destFolder": ["type": "string"]
                ],
                "required": ["sourcePath", "destFolder"]
            ]
        ]
    ]
]

let messages: [[String: Any]] = [
    ["role": "user", "content": "Move file report.pdf to Documents/PDFs"]
]

Task {
    do {
        let response = try await callOllama(messages: messages, tools: tools)
        if let choices = response["choices"] as? [[String: Any]],
           let message = choices.first?["message"] as? [String: Any],
           let toolCalls = message["tool_calls"] as? [[String: Any]] {

            for call in toolCalls {
                guard let function = call["function"] as? [String: Any],
                      let name = function["name"] as? String,
                      let argsString = function["arguments"] as? String,
                      let argsData = argsString.data(using: .utf8),
                      let args = try? JSONSerialization.jsonObject(with: argsData) as? [String: Any] else {
                    print("Failed to parse tool call")
                    continue
                }
                print("Tool: \(name)")
                print("Arguments: \(args)")
            }
        } else {
            print("No tool calls found in response")
        }
    } catch {
        print("Error: \(error.localizedDescription)")
    }
    exit(0)
}

RunLoop.main.run()

