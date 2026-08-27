//
//  main.swift
//  TestSwift
//
//  Created by Anussha on 28/07/26.

import Foundation

struct SlowCounter: AsyncSequence {
    typealias Element = Int
    let limit: Int

    struct AsyncIterator: AsyncIteratorProtocol {
        var current = 0
        let limit: Int

        mutating func next() async -> Int? {
            guard current < limit else { return nil }
            current += 1
            print("Producer: producing \(current)")
            try? await Task.sleep(for: .milliseconds(500)) // simulate slow work
            return current
        }
    }

    func makeAsyncIterator() -> AsyncIterator {
        AsyncIterator(limit: limit)
    }
}

func testBackpressure() async {
    let sequence = SlowCounter(limit: 5)
    for await value in sequence {
        print("Consumer: got \(value)")
        try? await Task.sleep(for: .seconds(1)) // simulate slow consumer
    }
    print("Done")
}

Task {
    await testBackpressure()
    exit(0)
}

RunLoop.main.run()
