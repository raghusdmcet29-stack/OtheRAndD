//
//  MoveFileTool.swift
//  FolderWatchAgent
//
//  Created by Anussha on 10/07/26.
//

import Foundation

struct MoveFileTool:Tool{
    let name = "move_file"
    let description = "Move a file into a category subfolder inside Downloads"
    let parametersSchema: [String : Any] = [
        "type": "object",
        "properties": [
            "source_path": ["type": "string", "description": "Full path of file to move"],
            "category": ["type": "string", "description": "Category folder name, e.g. Images, Documents, Installers"]
        ],
        "required": ["source_path", "category"]
    ]
    
    func execute(arguments: [String: Any]) -> String {
        guard let sourcePath = arguments["source_path"] as? String,
              let category = arguments["category"] as? String else {
            return "Error: missing arguments"
        }
        
        let sourceURL = URL(fileURLWithPath: sourcePath)
        let folderURL = sourceURL.deletingLastPathComponent().appendingPathComponent(category)
       
        do{
            try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
            let destURL = uniquePath(for: sourceURL, in: folderURL)
            try FileManager.default.moveItem(at: sourceURL, to: destURL)
            return "Moved \(sourceURL.lastPathComponent) to \(category)/"
        }catch{
            return "Error moving file: \(error.localizedDescription)"
        }
    }
    
    private func uniquePath(for sourceURL: URL, in folderURL: URL) -> URL {
        let name = sourceURL.deletingLastPathComponent().lastPathComponent
        let ext = sourceURL.pathExtension
        var candidate = folderURL.appendingPathComponent(sourceURL.lastPathComponent)
        var counter = 1
        
        while FileManager.default.fileExists(atPath: candidate.path){
            let newName = ext.isEmpty ? "\(name)_\(counter)" : "\(name)_\(counter).\(ext)"
            candidate = folderURL.appendingPathComponent(newName)
            counter += 1
        }
        return candidate
    }
}
