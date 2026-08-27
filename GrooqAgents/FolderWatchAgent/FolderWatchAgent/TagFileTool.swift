//
//  TagFileTool.swift
//  FolderWatchAgent
//
//  Created by Anussha on 10/07/26.
//

import Foundation

struct TagFileTool:Tool{
    let name = "tag_file"
        let description = "Add a Finder tag (color label comment) to a file via xattr"
        let parametersSchema: [String: Any] = [
            "type": "object",
            "properties": [
                "source_path": ["type": "string", "description": "Full path of file to tag"],
                "tag": ["type": "string", "description": "Tag name, e.g. Reviewed, Important"]
            ],
            "required": ["source_path", "tag"]
        ]
    
    func execute(arguments: [String: Any]) -> String {
            guard let sourcePath = arguments["source_path"] as? String,
                  let tag = arguments["tag"] as? String else {
                return "Error: missing arguments"
            }

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
            process.arguments = ["-w", "com.apple.metadata:_kMDItemUserTags", tag, sourcePath]

            do {
                try process.run()
                process.waitUntilExit()
                return process.terminationStatus == 0 ? "Tagged \(sourcePath) with \(tag)" : "xattr failed"
            } catch {
                return "Error tagging file: \(error.localizedDescription)"
            }
        }
}
