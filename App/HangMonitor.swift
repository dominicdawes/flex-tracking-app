#if DEBUG
import Foundation

/// For speed tests only. Writes a line whenever the main thread takes over
/// 100 ms to answer, which a user would feel as a stutter or a freeze.
enum HangMonitor {
    static func startIfAsked() {
        guard let path = ProcessInfo.processInfo.environment["FLEX_HANG_LOG"] else { return }
        Thread.detachNewThread {
            FileManager.default.createFile(atPath: path, contents: nil)
            guard let log = FileHandle(forWritingAtPath: path) else { return }
            while true {
                let asked = Date()
                let answered = DispatchSemaphore(value: 0)
                DispatchQueue.main.async { answered.signal() }
                // The limit makes an endless loop show up instead of waiting forever.
                // Anything shorter is logged at its full length.
                _ = answered.wait(timeout: .now() + 120)
                let milliseconds = Int(Date().timeIntervalSince(asked) * 1000)
                if milliseconds >= 100 {
                    log.write(Data("\(Int(asked.timeIntervalSince1970)) \(milliseconds)\n".utf8))
                }
                Thread.sleep(forTimeInterval: 0.02)
            }
        }
    }
}
#endif
