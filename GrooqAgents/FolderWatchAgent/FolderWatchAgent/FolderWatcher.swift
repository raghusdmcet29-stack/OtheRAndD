//
//  FolderWatcher.swift
//  FolderWatchAgent
//
//  Created by Anussha on 10/07/26.
//

import Foundation

protocol FolderWatcherDelegate: AnyObject{
    func folderWatcher(_ watcher: FolderWatcher,didDetectNewFile url:URL)
}

final class FolderWatcher {
    private let folderURL : URL
    private var source : DispatchSourceFileSystemObject?
    private var fileDescriptor : CInt = -1
    private var knownFiles : Set<String> = []
    weak var delegate : FolderWatcherDelegate?
    
    init(folderURL:URL){
        self.folderURL = folderURL
    }
    
    func start(){
        knownFiles = currentFiles()
        fileDescriptor = open(folderURL.path,O_EVTONLY)
        guard fileDescriptor >= 0 else{
            print("Failed to open \(folderURL.path) for watching")
            return
        }
        
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fileDescriptor,
            eventMask: .write,
            queue: DispatchQueue.global(qos: .utility)
        )
        
        source.setEventHandler { [weak self] in
            self?.handleFolderChange()
        }
        
        source.setCancelHandler{ [weak self] in
            guard let self else {return}
            close(self.fileDescriptor)
        }
        self.source = source
        source.resume()
        print("watching \(folderURL.path)")
    }
    
    func stop(){
        source?.cancel()
        source = nil
    }
    
    private func currentFiles() -> Set<String> {
        let contents = (try? FileManager.default.contentsOfDirectory(
            at: folderURL,
            includingPropertiesForKeys: nil
        )) ?? []
        return Set(contents.map {$0.path})
    }
    
    private func handleFolderChange() {
        let latest = currentFiles()
        let added = latest.subtracting(knownFiles)
        knownFiles = latest
        
        for path in added{
            if isTemporaryFile(path) { continue }
            if isDirectory(path) { continue }
            delegate?.folderWatcher(self, didDetectNewFile: URL(fileURLWithPath: path))
        }
    }
    
    private func isTemporaryFile(_ path: String) -> Bool {
        let name = (path as NSString).lastPathComponent
        let ext = (name as NSString).pathExtension.lowercased()

        if ext == "download" || ext == "crdownload" {
            return true
        }

        // Matches macOS atomic-save temp files: something.sb-72ebb281-lu4vOT
        if name.range(of: #"\.sb-[a-f0-9]+-[A-Za-z0-9]+$"#, options: .regularExpression) != nil {
            return true
        }

        return false
    }
    private func isDirectory(_ path: String) -> Bool {
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: path, isDirectory: &isDir)
        return isDir.boolValue
    }
}
