// Utilities/Logger.swift
// Logging abstraction. Never call print() directly in game code.
// To swap backends later: change only the `logger` constant at the bottom.

import Foundation

enum LogLevel: String, Sendable {
    case debug, info, warning, error
}

protocol GameLogger: Sendable {
    func log(_ message: String, level: LogLevel, file: String, line: Int)
}

extension GameLogger {
    func log(
        _ message: String,
        level: LogLevel = .debug,
        file: String = #file,
        line: Int = #line
    ) {
        log(message, level: level, file: file, line: line)
    }
}

struct ConsoleLogger: GameLogger {
    func log(_ message: String, level: LogLevel, file: String, line: Int) {
        let filename = URL(fileURLWithPath: file).lastPathComponent
        print("[\(level.rawValue.uppercased())] \(filename):\(line) — \(message)")
    }
}

let logger: any GameLogger = ConsoleLogger()
