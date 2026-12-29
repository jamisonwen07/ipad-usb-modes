import Foundation
import ImageIO
import CoreGraphics

/// The helper owns one authenticated screen-capture service. A second request
/// is not made until the previous frame has been consumed. Never queue old
/// images, persist them or resolve a destination by host name.
@MainActor
final class DeviceFrameStream {
    private var child: Process?
    private var input: FileHandle?
    private let queue = DispatchQueue(label: "ipad.preview.frames", qos: .userInitiated)
    var receive: ((CGImage) -> Void)?
    var disconnected: (() -> Void)?

    static func arguments(wireless: Bool) -> [String] {
        wireless ? ["--wifi", "--frames"] : ["--frames"]
    }

    func start(_ identifier: String, wireless: Bool) throws {
        guard let url = Bundle.main.url(forAuxiliaryExecutable: "PreviewInput"),
              (22...40).contains(identifier.utf8.count), identifier.allSatisfy(\.isHexDigit)
        else { throw CocoaError(.fileReadInvalidFileName) }
        let process = Process()
        let pipe = Pipe(), output = Pipe()
        process.executableURL = url
        process.arguments = Self.arguments(wireless: wireless)
        process.standardInput = pipe
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        let writer = pipe.fileHandleForWriting
        _ = fcntl(writer.fileDescriptor, F_SETNOSIGPIPE, 1)
        try process.run()
        child = process
        input = writer
        try writer.write(contentsOf: Data((identifier + "\n").utf8))
        pull(output.fileHandleForReading)
    }

    private func pull(_ reader: FileHandle) {
        guard let input else { return }
        do { try input.write(contentsOf: Data("next\n".utf8)) }
        catch { disconnected?(); return }
        queue.async { [weak self] in
            let image = autoreleasepool { Self.readFrame(reader) }
            DispatchQueue.main.async {
                guard let self, self.child != nil else { return }
                guard let image else { self.disconnected?(); return }
                self.receive?(image)
                self.pull(reader)
            }
        }
    }

    nonisolated private static func readFrame(_ reader: FileHandle) -> CGImage? {
        func bytes(_ count: Int) -> Data? {
            var result = Data()
            while result.count < count {
                guard let part = try? reader.read(upToCount: count - result.count), !part.isEmpty else { return nil }
                result.append(part)
            }
            return result
        }
        guard let prefix = bytes(4) else { return nil }
        let size = prefix.reduce(0) { $0 * 256 + Int($1) }
        guard (1...24*1024*1024).contains(size), let data = bytes(size),
              let src = CGImageSourceCreateWithData(data as CFData, nil),
              let fields = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
              let w = fields[kCGImagePropertyPixelWidth] as? Int,
              let h = fields[kCGImagePropertyPixelHeight] as? Int,
              (1...8192).contains(w), (1...8192).contains(h), w * h <= 24_000_000 else { return nil }
        return CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }

    func stop() {
        receive = nil
        disconnected = nil
        try? input?.close()
        input = nil
        if let child, child.isRunning { child.terminate() }
        child = nil
    }
}
