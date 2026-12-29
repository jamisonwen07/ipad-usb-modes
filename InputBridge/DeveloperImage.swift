import Foundation

/// Runs only inside the helper after explicit approval. Never writes a device
/// identifier, personalization request or ticket into the image cache.
enum DeveloperImage {
    private static let build = "27C47"
    private static let files = ["BuildManifest.plist", "Image.dmg", "Image.dmg.trustcache"]

    private final class Transfer: NSObject, URLSessionDataDelegate, @unchecked Sendable {
        let done = DispatchSemaphore(value: 0)
        let limit: Int
        private var data = Data()
        private var success = false
        init(limit: Int) { self.limit = limit }

        func urlSession(_ session: URLSession, task: URLSessionTask,
                        willPerformHTTPRedirection response: HTTPURLResponse,
                        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
            completionHandler(nil)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive chunk: Data) {
            guard chunk.count <= limit - data.count else { dataTask.cancel(); return }
            data.append(chunk)
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
            success = error == nil && (task.response as? HTTPURLResponse)?.statusCode == 200
            done.signal()
        }

        func fetch(_ request: URLRequest, timeout: TimeInterval = 18) -> Data? {
            let config = URLSessionConfiguration.ephemeral
            config.urlCache = nil
            config.httpCookieStorage = nil
            config.urlCredentialStorage = nil
            config.timeoutIntervalForRequest = 25
            config.timeoutIntervalForResource = timeout
            let session = URLSession(configuration: config, delegate: self, delegateQueue: nil)
            defer { session.invalidateAndCancel() }
            session.dataTask(with: request).resume()
            guard done.wait(timeout: .now() + timeout + 2) == .success, success else { return nil }
            return data
        }
    }

    private static func get(_ index: Int, useCache: Bool = true) -> Data? {
        let name = files[index]
        let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?
            .appendingPathComponent("io.github.jamisonwen07.ipad-usb-modes/DDI/" + build, isDirectory: true)
        let file = cache?.appendingPathComponent(name)
        func verified(_ data: Data) -> Bool {
            data.withUnsafeBytes { usb_valid_file(Int32(index), $0.bindMemory(to: UInt8.self).baseAddress, $0.count) == 1 }
        }
        if useCache, let file, let info = try? file.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
           info.isRegularFile == true, let size = info.fileSize, size <= 40_000_000,
           let data = try? Data(contentsOf: file), verified(data) { return data }
        let base = "https://raw.githubusercontent.com/doronz88/DeveloperDiskImage/ddi-"
        guard let url = URL(string: base + build + "/PersonalizedImages/Xcode_iOS_DDI_Personalized/" + name),
              let data = Transfer(limit: 40_000_000).fetch(URLRequest(url: url), timeout: index == 1 ? 180 : 20), verified(data) else { return nil }
        if useCache, let cache, let file {
            try? FileManager.default.createDirectory(at: cache, withIntermediateDirectories: true)
            try? data.write(to: file, options: .atomic)
        }
        return data
    }

    private static let sign: SignImage = { input, count, output, capacity in
        guard let input, let output, let url = URL(string: "https://gs.apple.com/TSS/controller?action=2") else { return 0 }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("text/xml; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        request.setValue("InetURL/1.0", forHTTPHeaderField: "User-Agent")
        request.httpBody = Data(bytes: input, count: count)
        guard let response = Transfer(limit: capacity).fetch(request) else { return 0 }
        response.copyBytes(to: output, count: response.count)
        return response.count
    }

    #if IMAGE_CHECK
    static func checkSource() -> Bool {
        for index in files.indices {
            guard let data = get(index, useCache: false) else { return false }
            print("Verified \(files[index]) (\(data.count) bytes)")
        }
        return true
    }
    #endif

    static func mount() -> Bool {
        guard let manifest = get(0), let image = get(1), let trust = get(2) else { return false }
        return manifest.withUnsafeBytes { m in image.withUnsafeBytes { i in trust.withUnsafeBytes { t in
            usb_prepare(m.bindMemory(to: UInt8.self).baseAddress, m.count,
                        i.bindMemory(to: UInt8.self).baseAddress, i.count,
                        t.bindMemory(to: UInt8.self).baseAddress, t.count, sign) == 1
        }}}
    }
}
