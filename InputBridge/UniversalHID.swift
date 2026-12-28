// Compile-time declarations only. No framework code is copied or linked into the main app.
import Foundation

@frozen public struct HIDReport {
    public var storage: Data
    public init(data: Data) { fatalError() }
    public var data: Data { fatalError() }
}
