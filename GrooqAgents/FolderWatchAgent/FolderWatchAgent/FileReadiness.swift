//
//  FileReadiness.swift
//  FolderWatchAgent
//
//  Created by Anussha on 10/07/26.
//

import Foundation

protocol FileReadinessDelegate : AnyObject{
    func fileReadinessChecker(_ checker:FileReadinessChecker, fileIsReady url:URL)
    func fileReadinessChecker(_ checker:FileReadinessChecker, fileTimedOut url:URL)
}

final class FileReadinessChecker {
    weak var delegate : FileReadinessDelegate?
    
    private let pollInterval : TimeInterval
    private let maxAttempts : Int
    
    init(pollInterval: TimeInterval = 0.5, maxAttempts: Int = 20) {
        self.pollInterval = pollInterval
        self.maxAttempts = maxAttempts
    }
    
    func waitUntilReady(_ url:URL){
        DispatchQueue.global(qos: .utility).async {[weak self] in
            self?.pollLoop(url: url, lastSize: -1, stableCount: 0, attempt: 0)
            
        }
    }
    
    private func pollLoop(url: URL, lastSize: Int64, stableCount: Int, attempt: Int) {
        guard attempt < maxAttempts else {
            delegate?.fileReadinessChecker(self, fileTimedOut: url)
            return
        }
        
        guard let size = fileSize(url) else {
            Thread.sleep(forTimeInterval: pollInterval)
            pollLoop(url: url, lastSize: lastSize, stableCount: stableCount, attempt: attempt)
            return
        }
        
        if size == lastSize && size > 0 {
            let newStableCount = stableCount + 1
            if newStableCount >= 2{
                delegate?.fileReadinessChecker(self, fileIsReady: url)
                return
            }
            Thread.sleep(forTimeInterval: pollInterval)
            pollLoop(url: url, lastSize: size, stableCount: newStableCount, attempt: attempt + 1)
        }else {
            Thread.sleep(forTimeInterval: pollInterval)
            pollLoop(url: url, lastSize: size, stableCount: 0, attempt: attempt + 1)
        }
    }
    
    private func fileSize(_ url: URL) -> Int64? {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path) else{
            return nil
        }
        return attrs[.size] as? Int64
    }
}
