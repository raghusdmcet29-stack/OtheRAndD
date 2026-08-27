//
//  main.swift
//  ScreenshotOrganizerAgent
//
//  Created by Anussha on 03/07/26.
//

import Foundation
import Vision
import AppKit

let desktopURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop")

let baseOutputURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures/Screenshots")

let categories = ["Code","Receipts","Docs","Chats","Misc"]

// MARK: - Classification (keyword fallback — used when Ollama is unreachable)

let categoryKeywords : [String :[String]] = [
    "Code": ["func", "class", "import", "error:", "warning:", "xcode", "swift", "terminal", "git", "commit"],
    "Receipts": ["total", "invoice", "receipt", "$", "order confirmed", "payment", "subtotal", "tax"],
    "Chats": ["imessage", "whatsapp", "slack", "delivered", "read", "typing"],
    "Docs": ["subject:", "dear", "sincerely", "regards", "pdf", "page 1 of"]
]


//MARK: - OCR

func ocrText(from imageURL: URL) -> String {
    guard let nsImage = NSImage(contentsOf: imageURL),
          let cgImage = nsImage.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        return ""
    }
 
    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
 
    let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
    do {
        try handler.perform([request])
    } catch {
        print("OCR failed for \(imageURL.lastPathComponent): \(error)")
        return ""
    }
 
    // perform() is synchronous and blocks until analysis completes,
    // so request.results is guaranteed populated here. No closure, no continuation needed.
    guard let observations = request.results else { return "" }
    return observations
        .compactMap { $0.topCandidates(1).first?.string }
        .joined(separator: "\n")
}


// MARK: - Classification used when ollam not available

func keywordClassify(text: String, filename: String) -> String {
    let lowerText = text.lowercased()
    let lowerName = filename.lowercased()
 
    var scores: [String: Int] = [:]
    for (category, keywords) in categoryKeywords {
        for keyword in keywords {
            if lowerText.contains(keyword.lowercased()) || lowerName.contains(keyword.lowercased()) {
                scores[category, default: 0] += 1
            }
        }
    }
 
    if let best = scores.max(by: { $0.value < $1.value }), best.value > 0 {
        return best.key
    }
    return "Misc"
}


// MARK: - Classification by Ollama

struct OllamaRequest: Encodable {
    let model: String
    let prompt: String
    let stream: Bool
}

struct OllamaResponse: Decodable {
    let response: String
}
func ollamaClassify(text: String, filename: String) async -> String {
    guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
        return "Misc"
    }

    let validCategories = ["Code", "Receipts", "Docs", "Chats", "Misc"]

    let prompt = """
    Classify this screenshot's OCR text into exactly one category: \(validCategories.joined(separator: ", ")).
    Reply with ONLY the category word, nothing else.

    Filename: \(filename)
    OCR text:
    \(text.prefix(1500))
    """

    let candidateURLs = [
        "http://127.0.0.1:11434/api/generate",
        "http://localhost:11434/api/generate"
    ]

    let body = OllamaRequest(model: "llama3.2:3b", prompt: prompt, stream: false)
    guard let bodyData = try? JSONEncoder().encode(body) else {
        print("Failed to encode Ollama request. Trying own server.")
        return await serverClassify(text: text, filename: filename)
    }

    for urlString in candidateURLs {
        guard let url = URL(string: urlString) else { continue }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 120
        request.httpBody = bodyData

        do {
            print("Sending to Ollama at \(urlString) for classification: \(filename)...")
            let (data, _) = try await URLSession.shared.data(for: request)
            let decoded = try JSONDecoder().decode(OllamaResponse.self, from: data)
            let category = decoded.response.trimmingCharacters(in: .whitespacesAndNewlines)
            return validCategories.contains(category) ? category : keywordClassify(text: text, filename: filename)
        } catch {
            print("Ollama unreachable at \(urlString) (\(error.localizedDescription)). Trying next URL if available.")
            continue
        }
    }

    print("All Ollama URLs unreachable. Trying own server.")
    return await serverClassify(text: text, filename: filename)
}

func serverClassify(text: String, filename: String) async -> String {
    print("OCR text being sent (\(text.count) chars): \(text.prefix(200))")
    let validCategories = ["Code", "Receipts", "Docs", "Chats", "Misc"]
    let candidateServers = [
        "http://127.0.0.1:8080/classify",   // ClassifyServer (Groq)
        "http://127.0.0.1:8081/classify"    // LocalLLMServer (offline llama.cpp)
    ]

    for urlString in candidateServers {
        guard let url = URL(string: urlString) else { continue }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 30
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["text": text, "filename": filename])

        do {
            print("Sending to server at \(urlString) for classification: \(filename)...")
            let (data, _) = try await URLSession.shared.data(for: request)
            guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let category = json["category"] as? String else {
                print("Server response malformed at \(urlString). Trying next server if available.")
                continue
            }
            return validCategories.contains(category) ? category : keywordClassify(text: text, filename: filename)
        } catch {
            print("Server unreachable at \(urlString) (\(error.localizedDescription)). Trying next server if available.")
            continue
        }
    }

    print("All servers unreachable. Falling back to keyword classifier.")
    return keywordClassify(text: text, filename: filename)
}
// MARK: - File Handling

func isScreenshot(_ url: URL) -> Bool {
    let name = url.lastPathComponent
    guard !name.hasPrefix(".") else { return false }   // skip temp/hidden files during capture

    let lowerName = name.lowercased()
    let validExt = ["png", "jpg", "jpeg"].contains(url.pathExtension.lowercased())
    return validExt && (lowerName.contains("screenshot") || lowerName.contains("screen shot"))
}
func waitUntilFileIsReady(_ url:URL,attempts:Int = 15,interval: TimeInterval = 0.2)->Bool{
    var lastSize : Int64 = -1
    for _ in 0..<attempts{
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? Int64 else {
            Thread.sleep(forTimeInterval: interval)
            continue
        }
        if size == lastSize && size > 0{
            return true
        }
        lastSize = size
        Thread.sleep(forTimeInterval: interval)
    }
    return false
}

func uniquePath(for url:URL)->URL{
    var candidate = url
    var counter = 1
    let base = url.deletingPathExtension().lastPathComponent
    let ext = url.pathExtension
    let dir = url.deletingLastPathComponent()
    
    while FileManager.default.fileExists(atPath: candidate.path){
        candidate = dir.appendingPathComponent("\(base)_\(counter).\(ext)")
        counter += 1
    }
    return candidate
}

func procesScreeenShot(at url:URL) async{
    guard waitUntilFileIsReady(url) else{
        print("File never stabilized, skipping: \(url.lastPathComponent)")
        return
    }
    
    let text = ocrText(from: url) // stays sync — Vision perform() is blocking, not async
   // let category = classify(text: text, filename: url.lastPathComponent)
    let category = await ollamaClassify(text: text, filename: url.lastPathComponent)
    let categoryDir = baseOutputURL.appendingPathComponent(category)
    do{
        try FileManager.default.createDirectory(at: categoryDir, withIntermediateDirectories: true)
    }catch{
        print("Failed to create category dir \(category): \(error)")
        return
    }
    
    let destination = uniquePath(for: categoryDir.appendingPathComponent(url.lastPathComponent))
    
    do{
        try FileManager.default.moveItem(at: url, to: destination)
        let moved = FileManager.default.fileExists(atPath: destination.path)
        print("[\(category)] \(url.lastPathComponent) -> \(destination.path) (verified: \(moved))")
    }catch {
        print("Move failed for \(url.lastPathComponent): \(error)")
    }
}

// MARK: - Watcher

final class ScreenshotWatcher {
    private var knownFiles : Set<String>
    private let source : DispatchSourceFileSystemObject
    private let fd : Int32
    private let workQueue = DispatchQueue(label: "com.anuraag.ScreenshotOrganizerAgent.work")
    
    init(watching directory: URL) {
        self.knownFiles = Set(
            (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        )

        let openedFd = open(directory.path, O_EVTONLY)
        guard openedFd >= 0 else {
            fatalError("Failed to open \(directory.path): \(String(cString: strerror(errno))). Check Full Disk Access permissions.")
        }
        self.fd = openedFd

        self.source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename],   // .rename catches atomic temp->final screenshot writes
            queue: DispatchQueue.global()   // event detection stays off main thread
        )

        source.setEventHandler { [weak self] in
            print("DispatchSource event fired")
            self?.scanForNewFiles(in: directory)
        }
        source.setCancelHandler { [fd] in
            close(fd)
        }
    }
    
    func start(){
        print("Watching \(desktopURL.path) for screenshots...")
        source.resume()
    }
    
    private func scanForNewFiles(in directory: URL) {
        let current = Set((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        )
        let newFiles = current.subtracting(knownFiles)
        knownFiles = current
        
        let screenshotURLs = newFiles
            .map{directory.appendingPathComponent($0)}
            .filter{isScreenshot($0)}
        
        guard !screenshotURLs.isEmpty else { return }
         
                // OCR + move work is dispatched to a dedicated serial background queue.
                // Keeps heavy/blocking work off the DispatchSource's own callback path
                // and guarantees screenshots are processed one at a time, in order.
        
 // without ollam
       /* workQueue.async {
            for url in screenshotURLs {
                procesScreeenShot(at: url)
            }
        }*/
        // for ollama
        workQueue.async {
            Task {
                for url in screenshotURLs {
                    await procesScreeenShot(at: url)   // sequential — one at a time, in order
                }
            }
        }
    }
}

// MARK: - Entry Point
// Main thread only runs RunLoop — never touches OCR, file I/O, or classification.

let watcher = ScreenshotWatcher(watching: desktopURL)
watcher.start()

RunLoop.main.run()
