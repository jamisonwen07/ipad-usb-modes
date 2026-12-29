import Foundation
import ImageIO
import Vision

/// Invalidate the previous observation even when the next read fails.
struct PreviewTicket {
    private var issued: (id: String, time: TimeInterval)?

    mutating func issue(at time: TimeInterval) -> String {
        let id = UUID().uuidString
        issued = (id, time)
        return id
    }

    mutating func invalidate() { issued = nil }

    mutating func consume(_ id: String, at time: TimeInterval) -> Bool {
        guard let issued, id == issued.id else { return false }
        invalidate()
        return (0..<20).contains(time - issued.time)
    }
}

/// Coordinates always refer to the original top-left USB image, never the Mac window.
struct PreviewAction {
    let ticket: String
    let events: [PreviewCommand]

    init?(_ args: [String], size: CGSize) {
        guard args.count >= 2, !args[1].isEmpty, size.width > 0, size.height > 0 else { return nil }
        ticket = args[1]
        func point(_ offset: Int) -> CGPoint? {
            guard let x = Double(args[offset]), let y = Double(args[offset + 1]),
                  x >= 0, x < size.width, y >= 0, y < size.height else { return nil }
            return CGPoint(x: x / size.width, y: y / size.height)
        }
        switch args[0] {
        case "home" where args.count == 2:
            events = [PreviewCommand(action: .home)]
        case "tap" where args.count == 4, "swipe" where args.count == 6:
            guard let start = point(2), let end = point(args.count - 2) else { return nil }
            let horizontal = size.width > size.height
            // The helper interpolates pressed reports up to the final point before lifting.
            events = [PreviewCommand(action: .down, point: start, landscape: horizontal),
                      PreviewCommand(action: .up, point: end, landscape: horizontal)]
        case "text" where args.count == 3:
            let keys = args[2].utf8.map { PreviewCommand.usage(for: String(UnicodeScalar($0))) }
            guard (1...16).contains(keys.count), !keys.contains(nil) else { return nil }
            events = keys.map { PreviewCommand(action: .key, key: $0) }
        default: return nil
        }
    }
}

enum AgentImage {
    static func render(_ image: CGImage, ocr: Bool, language: String) throws -> Data {
        if !ocr {
            let data = NSMutableData()
            guard let dest = CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil) else {
                throw CocoaError(.fileWriteUnknown)
            }
            CGImageDestinationAddImage(dest, image, [kCGImageDestinationLossyCompressionQuality: 0.88] as CFDictionary)
            guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
            return data as Data
        }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        if language != "en", let languages = try? request.supportedRecognitionLanguages(),
           let primary = languages.first(where: { $0 == language || $0.hasPrefix(language + "-") }) {
            request.recognitionLanguages = [primary, "en-US"]
        } else { request.recognitionLanguages = ["en-US"] }
        try VNImageRequestHandler(cgImage: image).perform([request])
        let items = (request.results ?? []).compactMap { line -> [String: Any]? in
            guard let candidate = line.topCandidates(1).first else { return nil }
            let box = line.boundingBox
            return ["text": candidate.string, "x": Int(box.midX * CGFloat(image.width)),
                    "y": Int((1 - box.midY) * CGFloat(image.height))]
        }
        return try JSONSerialization.data(withJSONObject: items)
    }
}

/// A short-lived, same-user Unix socket. No launch service, TCP listener or saved screenshots.
/// Wire format: bounded length-prefixed JSON request, then metadata and an optional payload.
private enum AgentSocket {
    enum Failure: Error { case invalid }
    static var path: String? {
        var buffer = [CChar](repeating: 0, count: 1024)
        let n = confstr(_CS_DARWIN_USER_TEMP_DIR, &buffer, buffer.count)
        guard n > 1, n <= buffer.count else { return nil }
        let directory = String(cString: buffer)
        var info = stat()
        guard lstat(directory, &info) == 0, info.st_uid == geteuid(), info.st_mode & 0o077 == 0 else { return nil }
        return (directory as NSString).appendingPathComponent("ipad-usb-v1.sock")
    }

    static func open(_ path: String, server: Bool) throws -> Int32 {
        var address = sockaddr_un()
        let bytes = Array(path.utf8) + [UInt8(0)]
        guard bytes.count <= MemoryLayout.size(ofValue: address.sun_path) else { throw Failure.invalid }
        address.sun_family = sa_family_t(AF_UNIX)
        address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: bytes) }
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw Failure.invalid }
        _ = fcntl(fd, F_SETFD, FD_CLOEXEC)
        let length = socklen_t(address.sun_len)
        let result = withUnsafePointer(to: &address) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                server ? Darwin.bind(fd, $0, length) : Darwin.connect(fd, $0, length)
            }
        }
        guard result == 0 else { close(fd); throw Failure.invalid }
        return fd
    }

    static func check(_ fd: Int32, waitingForVision: Bool = false) throws {
        var uid: uid_t = 0, gid: gid_t = 0
        // First use may load Vision models. Keep the shorter bound for input and server reads.
        var timeout = timeval(tv_sec: waitingForVision ? 40 : 8, tv_usec: 0)
        var yes: Int32 = 1
        let length = socklen_t(MemoryLayout<timeval>.size)
        guard getpeereid(fd, &uid, &gid) == 0, uid == geteuid(),
              setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, 4) == 0,
              setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, length) == 0,
              setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, length) == 0 else { throw Failure.invalid }
    }

    static func send(_ data: Data, to file: FileHandle) throws {
        var size = UInt32(data.count).bigEndian
        try file.write(contentsOf: withUnsafeBytes(of: &size) { Data($0) })
        if !data.isEmpty { try file.write(contentsOf: data) }
    }

    static func receive(_ file: FileHandle, limit: Int = 2048) throws -> Data {
        func read(_ count: Int) throws -> Data {
            var data = Data()
            while data.count < count {
                guard let chunk = try file.read(upToCount: count - data.count), !chunk.isEmpty else { throw Failure.invalid }
                data.append(chunk)
            }
            return data
        }
        let size = try read(4).reduce(0) { $0 * 256 + Int($1) }
        guard size <= limit else { throw Failure.invalid }
        return try read(size)
    }
}

struct AgentReply {
    var metadata: [String: Any]
    var data = Data()
    init(_ metadata: [String: Any], _ data: Data = Data()) { self.metadata = metadata; self.data = data }
    static func error(_ reason: String) -> Self { Self(["error": reason]) }
}

@MainActor
final class PreviewAgent {
    private var listener: DispatchSourceRead?
    private var busy = false
    private var connection: Int32 = -1
    var handle: (([String]) async -> AgentReply)?

    func start() throws {
        guard let path = AgentSocket.path else { throw AgentSocket.Failure.invalid }
        var info = stat()
        if lstat(path, &info) == 0 {
            guard info.st_uid == geteuid(), info.st_mode & S_IFMT == S_IFSOCK else { throw AgentSocket.Failure.invalid }
            if let other = try? AgentSocket.open(path, server: false) {
                close(other)
                throw AgentSocket.Failure.invalid
            }
            guard errno == ECONNREFUSED else { throw AgentSocket.Failure.invalid }
            unlink(path)
        }
        let fd = try AgentSocket.open(path, server: true)
        guard chmod(path, 0o600) == 0, listen(fd, 2) == 0, fcntl(fd, F_SETFL, O_NONBLOCK) == 0 else {
            close(fd); unlink(path); throw AgentSocket.Failure.invalid
        }
        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main)
        source.setCancelHandler { close(fd) }
        source.setEventHandler { [weak self] in self?.acceptOne(fd) }
        listener = source
        source.resume()
    }

    func stop() {
        guard let listener else { return }
        self.listener = nil
        handle = nil
        listener.cancel()
        if let path = AgentSocket.path { unlink(path) }
        if connection >= 0 { shutdown(connection, SHUT_RDWR) }
    }

    private func acceptOne(_ socket: Int32) {
        guard listener != nil else { return }
        let fd = accept(socket, nil, nil)
        guard fd >= 0 else { return }
        guard !busy, fcntl(fd, F_SETFL, 0) == 0 else { close(fd); return }
        _ = fcntl(fd, F_SETFD, FD_CLOEXEC)
        connection = fd
        busy = true
        Task {
            let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
            defer { connection = -1; busy = false; try? file.close() }
            do {
                let args = try await Task.detached(priority: .userInitiated) {
                    try AgentSocket.check(fd)
                    let request = try AgentSocket.receive(file)
                    return try JSONDecoder().decode([String].self, from: request)
                }.value
                guard let handle else { return }
                let reply = await handle(args)
                guard listener != nil else { return }
                let header = try JSONSerialization.data(withJSONObject: reply.metadata)
                try await Task.detached(priority: .userInitiated) {
                    try AgentSocket.send(header, to: file)
                    try AgentSocket.send(reply.data, to: file)
                }.value
            } catch { return }
        }
    }
}

@objc(PreviewAgentCLI)
final class PreviewAgentCLI: NSObject {
    @objc static func run() -> Int32 {
        var args = Array(CommandLine.arguments.dropFirst(2))
        func fail(_ message: String) -> Int32 {
            FileHandle.standardError.write(Data((message + "\n").utf8))
            return 1
        }
        guard let action = args.first, ["status", "ocr", "frame", "home", "tap", "swipe", "text"].contains(action) else {
            return fail("--agent status | ocr | frame | home TICKET | tap TICKET X Y | swipe TICKET X Y X2 Y2 | text TICKET < stdin")
        }
        do {
            if action == "text" {
                guard args.count == 2, let bytes = try FileHandle.standardInput.read(upToCount: 17),
                      let value = String(data: bytes, encoding: .utf8) else { return fail("invalid text") }
                args.append(value)
            }
            guard let path = AgentSocket.path else { return fail("unavailable") }
            let fd = try AgentSocket.open(path, server: false)
            let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
            defer { try? file.close() }
            try AgentSocket.check(fd, waitingForVision: action == "ocr")
            try AgentSocket.send(JSONEncoder().encode(args), to: file)
            let header = try AgentSocket.receive(file)
            let payload = try AgentSocket.receive(file, limit: 32 * 1024 * 1024)
            guard var fields = try JSONSerialization.jsonObject(with: header) as? [String: Any] else {
                return fail("invalid response")
            }
            if fields["error"] != nil { return fail(String(decoding: header, as: UTF8.self)) }
            if action == "frame" {
                FileHandle.standardError.write(header + [10])
                try FileHandle.standardOutput.write(contentsOf: payload)
            } else {
                if action == "ocr" { fields["items"] = try JSONSerialization.jsonObject(with: payload) }
                try FileHandle.standardOutput.write(contentsOf: JSONSerialization.data(withJSONObject: fields) + [10])
            }
            return 0
        } catch { return fail("Agent unavailable or busy. Check the iPad connection and Agent access.") }
    }
}
