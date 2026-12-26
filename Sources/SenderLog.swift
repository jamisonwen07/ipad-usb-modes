import OSLog

// No upstream log files or stdout. Treat every sender diagnostic as private.
enum Log {
    private static let logger = Logger(subsystem: "io.github.jamisonwen07.ipad-usb-modes",
                                       category: "OpenDisplay")
    static func info(_ message: String) {
        logger.debug("\(message, privacy: .private)")
    }
}
