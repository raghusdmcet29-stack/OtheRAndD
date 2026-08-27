//
//  main.swift
//  Regex Generator
//
//  Created by Anussha on 02/07/26.
//

import Foundation

func runRegexGenerator(description: String) async {
    print("Generating... (this may take up to a minute on local hardware)")

    do {
        let result = try await OllamaClient.generateRegex(description: description)
        print("\n\(result)")
    } catch {
        print("Error: \(error.localizedDescription)")
        print("Make sure Ollama is running: check with 'curl http://localhost:11434'")
    }
}

let args = CommandLine.arguments
guard args.count > 1 else {
    print("Usage: RegexGeneratorCLI \"description of pattern\"")
    print("Example: RegexGeneratorCLI \"match email addresses\"")
    exit(1)
}

let description = args.dropFirst().joined(separator: " ")

Task {
    await runRegexGenerator(description: description)
    exit(0)
}

RunLoop.main.run()


