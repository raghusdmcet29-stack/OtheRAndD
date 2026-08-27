//
//  main.swift
//  RealtimeAgent
//
//  Created by Anussha on 01/07/26.
//

import Foundation

// MARK: - Tool

protocol Tool {
    var name: String { get }
    var description: String { get }
    var parameters: [String: Any] { get } // JSON schema
    func execute(_ args: [String: Any]) -> String
}

// MARK: - Tools

// NEW
let watchURL = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Downloads")
let watchPath = watchURL.path

struct MoveFileTool: Tool {
    let name = "move_file"
    let description = "Move a file to a destination folder relative to home directory"
    let parameters: [String: Any] = [
        "type": "object",
        "properties": [
            "filename": ["type": "string"],
            "destFolder": ["type": "string"] // e.g. "Documents/PDFs"
        ],
        "required": ["filename", "destFolder"]
    ]

    func execute(_ args: [String: Any]) -> String {
        guard let name = args["filename"] as? String,
              let dest = args["destFolder"] as? String else {
            return "invalid tool arguments: \(args)"
        }
        let src = "\(watchPath)/\(name)"
        let destDir = "\(NSHomeDirectory())/\(dest)"
        
        do {
            try FileManager.default.createDirectory(atPath: destDir, withIntermediateDirectories: true)
        } catch {
            return "failed to create folder \(dest): \(error.localizedDescription)"
        }
        let finalPath = uniquePath(forDirectory: destDir, filename: name)
        
        do {
            try FileManager.default.moveItem(atPath: src, toPath: finalPath)
            
            // 1. Force print the success status directly to the console
            let successMsg = "moved \(name) to \(dest)/\((finalPath as NSString).lastPathComponent)"
            print("🔴 TOOL DIRECT LOG: \(successMsg)")
            return successMsg
            
        } catch {
            // 2. Force print the failure status directly to the console
            let failureMsg = "failed to move \(name): \(error.localizedDescription)"
            print("🔴 TOOL DIRECT LOG: \(failureMsg)")
            return failureMsg
        }
    }

        private func uniquePath(forDirectory dir: String, filename: String) -> String {
            let base = (filename as NSString).deletingPathExtension
            let ext = (filename as NSString).pathExtension
            var candidate = "\(dir)/\(filename)"
            var counter = 1
            while FileManager.default.fileExists(atPath: candidate) {
                candidate = ext.isEmpty ? "\(dir)/\(base) (\(counter))" : "\(dir)/\(base) (\(counter)).\(ext)"
                counter += 1
            }
            return candidate
        }
}

let moveTool = MoveFileTool()

// MARK: - Groq API

func toolSchema(_ tools: [Tool]) -> [[String: Any]] {
    tools.map {
        ["type": "function",
         "function": ["name": $0.name, "description": $0.description, "parameters": $0.parameters]]
    }
}

func toolMap(_ tools: [Tool]) -> [String: Tool] {
    Dictionary(uniqueKeysWithValues: tools.map { ($0.name.lowercased(), $0) })
}

func callGroq(messages: [[String: Any]], tools: [Tool]) async throws -> [String: Any] {
    guard let apiKey = ProcessInfo.processInfo.environment["GROQ_API_KEY"] else {
        fatalError("GROQ_API_KEY not set. Set it in Xcode scheme env vars or export it before running.")
    }

    var req = URLRequest(url: URL(string: "https://api.groq.com/openai/v1/chat/completions")!)
    req.httpMethod = "POST"
    req.timeoutInterval = 30
    req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    let body: [String: Any] = [
        "model": "llama-3.3-70b-versatile",
        "messages": messages,
        "tools": toolSchema(tools)
    ]
    req.httpBody = try JSONSerialization.data(withJSONObject: body)
    if let prettyData = try? JSONSerialization.data(withJSONObject: body, options: .prettyPrinted),
           let prettyString = String(data: prettyData, encoding: .utf8) {
            print("Request:\n\(prettyString)")
        }
    let (data, _) = try await URLSession.shared.data(for: req)
    guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        print("Groq returned malformed JSON")
        return ["error": ["message": "malformed response"]]
    }
    if let error = json["error"] as? [String: Any] {
        print("Groq API error: \(error)")
    }
    return json
}

// MARK: - Agent Loop

func runAgent(task: String, tools: [Tool]) async throws {
    let messages: [[String: Any]] = [["role": "user", "content": task]]
    let lookup = toolMap(tools)

    var response: [String: Any]? = nil
    var lastError: Error? = nil

    for attempt in 1...3 { // retry only on actual request failure
        do {
            response = try await callGroq(messages: messages, tools: tools)
            break
        } catch {
            lastError = error
            print("Request attempt \(attempt) failed: \(error). Retrying...")
        }
    }

    guard let response = response else {
        print("Gave up after retries: \(lastError?.localizedDescription ?? "unknown error")")
        return
    }

    guard let choices = response["choices"] as? [[String: Any]], !choices.isEmpty else {
        print("No response from Groq")
        return
    }

    guard let message = choices[0]["message"] as? [String: Any] else {
        print("Malformed message in Groq response")
        return
    }

    guard let toolCalls = message["tool_calls"] as? [[String: Any]] else {
        print("Agent: \(message["content"] as? String ?? "")")
        return
    }

    for call in toolCalls {
        guard let function = call["function"] as? [String: Any],
              let name = function["name"] as? String,
              let argsStr = function["arguments"] as? String else {
            print("Malformed tool_call, skipping: \(call)")
            continue
        }
        let args = (try? JSONSerialization.jsonObject(with: argsStr.data(using: .utf8)!)) as? [String: Any] ?? [:]

        guard let tool = lookup[name.lowercased()] else { continue }
        print("args:\(args)")
        let result = tool.execute(args)
        print("Tool[\(name)]: \(result)")
    }
}

// MARK: - Realtime Watcher

var seen = Set<String>((try? FileManager.default.contentsOfDirectory(atPath: watchPath)) ?? [])

let fd = open(watchPath, O_EVTONLY)
guard fd >= 0 else {
    fatalError("Could not open \(watchPath) for watching")
}

let source = DispatchSource.makeFileSystemObjectSource(
    fileDescriptor: fd, eventMask: .write, queue: .main
)

source.setEventHandler {
    let current = Set((try? FileManager.default.contentsOfDirectory(atPath: watchPath)) ?? [])
    let newFiles = current.subtracting(seen)
    seen = current
    let partialDownloadExtensions: Set<String> = ["crdownload", "download", "part"]
    
    for file in newFiles where !file.hasPrefix(".") {
        let ext = (file as NSString).pathExtension.lowercased()
            guard !partialDownloadExtensions.contains(ext) else { continue }
        Task {
           
            let fileURL = watchURL.appendingPathComponent(file)
            
            // 1. Silent Pre-check: If it's already missing, another event thread handled it.
            guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
            
            guard await waitUntilFileIsReady(at: fileURL) else {
                // 2. Only print if it actually existed when we started but failed during verification
                if FileManager.default.fileExists(atPath: fileURL.path) {
                    print("Skipping \(file): File could not be verified.")
                }
                return
            }
            
            let task = """
            A new file '\(file)' appeared in \(watchPath). \
            Decide where it belongs (e.g. Documents/PDFs, Documents/Images, Documents/Installers, Documents/Archives) \
            based on its extension and move it using move_file. If unsure, leave it where it is.
            """
            try? await runAgent(task: task, tools: [moveTool])
        }
    }
}

/// Periodically checks file attributes until size stops changing (safe for large downloads)
@Sendable func waitUntilFileIsReady(at url: URL) async -> Bool {
    var lastSize: Int64 = -1
    var stableIterations = 0
    
    // 150 iterations * 0.2s = 30 seconds max wait time per file
    for _ in 1...150 {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let currentSize = attributes[.size] as? Int64 else {
            try? await Task.sleep(nanoseconds: 200_000_000)
            continue
        }
        
        if currentSize == lastSize && currentSize > 0 {
            stableIterations += 1
            if stableIterations >= 15 { // File size is stable for 0.6 seconds
                return true
            }
        } else {
            lastSize = currentSize
            stableIterations = 0
        }
        
        try? await Task.sleep(nanoseconds: 200_000_000)
    }
    
    return false
}

source.setCancelHandler {
    close(fd)
}

source.resume()
print("RealtimeAgent watching \(watchPath)... (Ctrl+C to stop)")

RunLoop.main.run()
