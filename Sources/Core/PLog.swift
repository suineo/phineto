import Foundation

/// 统一日志出口。真机上用 NSLog/print 即可；后续要接系统日志再在这里收口。
enum PLog {
    static func debug(_ message: @autoclosure () -> String,
                      file: String = #file, line: Int = #line) {
        #if DEBUG
        let tag = (file as NSString).lastPathComponent
        print("[Phineto][\(tag):\(line)] \(message())")
        #endif
    }

    static func error(_ message: @autoclosure () -> String,
                      file: String = #file, line: Int = #line) {
        let tag = (file as NSString).lastPathComponent
        NSLog("[Phineto][\(tag):\(line)] %@", message())
    }
}
