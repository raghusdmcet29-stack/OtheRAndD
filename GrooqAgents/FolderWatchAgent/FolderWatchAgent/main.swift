//
//  main.swift
//  FolderWatchAgent
//
//  Created by Anussha on 10/07/26.
//

import Foundation

final class AgentRunner: FolderWatcherDelegate, FileReadinessDelegate {
    private let readinessChecker = FileReadinessChecker()
    private let groqAgent: GroqAgent
    
    init() {
        let apiKey = ProcessInfo.processInfo.environment["GROQ_API_KEY"] ?? ""
        groqAgent = GroqAgent(key: apiKey, tools: [MoveFileTool(), TagFileTool()])
        readinessChecker.delegate = self
    }
    
    func folderWatcher(_ watcher:FolderWatcher, didDetectNewFile url:URL){
        print("New file detected: \(url.lastPathComponent)")
        readinessChecker.waitUntilReady(url)
    }
    
    func fileReadinessChecker(_ checker: FileReadinessChecker, fileIsReady url: URL) {
        print("File ready: \(url.lastPathComponent)")
       Task {
            await groqAgent.run(for: url)
        }
    }
    
    func fileReadinessChecker(_ checker: FileReadinessChecker, fileTimedOut url: URL) {
        print("Timed out waiting for \(url.lastPathComponent) to stabilize")
    }
}

let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)[0]
let watcher = FolderWatcher(folderURL: downloads)
let runner = AgentRunner()
watcher.delegate = runner
watcher.start()
RunLoop.main.run()

    

