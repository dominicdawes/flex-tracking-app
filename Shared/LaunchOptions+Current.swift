import FlexCore
import Foundation

extension LaunchOptions {
    /// This launch's options. Release builds ignore launch arguments.
    static var current: LaunchOptions {
        #if DEBUG
        LaunchOptions(arguments: ProcessInfo.processInfo.arguments)
        #else
        LaunchOptions()
        #endif
    }
}
