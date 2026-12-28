// Swift declarations for the Xcode 27 developer frameworks. This file only produces
// a .swiftmodule. The private ABI stays in the optional, separate PreviewInput process.
import Foundation
import UniversalHID

public protocol DeviceCapabilityProtocol {}
public protocol DeviceCapability { associatedtype ProtocolType }
public struct CapabilityStaticMember<C> {}

public class DeviceManager {
    public static var shared: DeviceManager { fatalError() }
    public var devices: [UUID: RemoteDevice] { fatalError() }
    public var fullyInitialized: Bool { fatalError() }
}

public class RemoteDevice {
    public var deviceIdentifier: UUID { fatalError() }
    public var currentLockState: LockState { get async throws { fatalError() } }
    public final func acquireDeviceUsageAssertion(withReason: String, options: UsageAssertionOptions) async throws -> DeviceUsageAssertion { fatalError() }
    public func supports<C: DeviceCapability>(_ member: CapabilityStaticMember<C>) -> Bool { fatalError() }
    public func getImplementation<C: DeviceCapability>(for member: CapabilityStaticMember<C>) async throws -> C.ProtocolType { fatalError() }
}

public class DeviceUsageAssertion {}
public struct DevicePreparedness {
    public static var developerDiskImageServicesEnabled: DevicePreparedness { fatalError() }
}
public struct UsageAssertionOptions {
    public init(requiredPreparedness: DevicePreparedness) { fatalError() }
}

public struct LockState {
    public var isPasscodeRequired: Bool { fatalError() }
    public var hasBeenUnlockedSinceBoot: Bool { fatalError() }
}
public struct HIDServiceID {}
public struct HIDServiceDescriptor { public var serviceID: HIDServiceID { fatalError() } }
public protocol UniversalHIDService: DeviceCapabilityProtocol {
    func sendReport(_ report: HIDReport, to id: HIDServiceID) throws
    func fetchConnectedServiceDescriptors() async throws -> [HIDServiceDescriptor]
    func sendBarrier()
}
public struct UniversalHIDServiceCapability: DeviceCapability {
    public typealias ProtocolType = any UniversalHIDService
}

public enum DeviceOrientation {
    case portrait, portraitUpsideDown, landscapeLeft, landscapeRight, faceUp, faceDown, unknown
}
public struct OrientationInfo {
    public var currentDeviceOrientation: DeviceOrientation { fatalError() }
    public var currentDeviceNonFlatOrientation: DeviceOrientation { fatalError() }
    public var currentDeviceOrientationLocked: Bool { fatalError() }
}
public protocol OrientationControl: DeviceCapabilityProtocol {
    func currentDeviceOrientation() async throws -> OrientationInfo
}
public struct OrientationControlCapability: DeviceCapability {
    public typealias ProtocolType = any OrientationControl
}
extension CapabilityStaticMember where C: DeviceCapability {
    public static var orientationControl: CapabilityStaticMember<OrientationControlCapability> { fatalError() }
    public static var universalHidService: CapabilityStaticMember<UniversalHIDServiceCapability> { fatalError() }
}

public enum HIDButtonState { case up, down }
public struct HIDKeyboardUsageCode { public init(rawValue: UInt16) { fatalError() } }
public protocol HIDKeyboard: DeviceCapabilityProtocol {
    func send(key: HIDKeyboardUsageCode, state: HIDButtonState) throws
    func sendBarrier()
}
public struct KeyboardHIDCapability: DeviceCapability {
    public typealias ProtocolType = any HIDKeyboard
}
public struct HIDDeviceCapability {}
extension CapabilityStaticMember where C == HIDDeviceCapability {
    public static var keyboard: CapabilityStaticMember<KeyboardHIDCapability> { fatalError() }
}
