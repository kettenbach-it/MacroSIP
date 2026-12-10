import Foundation
import IOKit
import IOKit.hid
import MacroSIPCore

/// The headset buttons controller of the app: `HeadsetController` (MacroSIPCore) on IOKit.
typealias HeadsetButtons = HeadsetController<IOKitHID>

extension HeadsetController where HID == IOKitHID {
    /// The app's controller: IOKit, logging to the app log.
    convenience init(handler: @escaping Handler, deviceChanged: @escaping DeviceHandler, permissionChanged: PermissionHandler? = nil) {
        self.init(hid: IOKitHID(), log: { level, text in
            switch level {
            case .debug: AppLog.app.debug(text)
            case .info: AppLog.app.info(text)
            case .error: AppLog.app.error(text)
            }
        }, handler: handler, deviceChanged: deviceChanged, permissionChanged: permissionChanged)
    }
}

/// `HeadsetHID` on IOKit: each method is the IOKit call of the same name. Callbacks are Swift closures
/// kept in boxes whose pointer is the IOKit context; a box lives until its object's cancel handler ran
/// (IOKit delivers nothing after that).
final class IOKitHID: HeadsetHID {
    typealias Manager = IOHIDManager
    typealias Device = IOHIDDevice
    typealias Element = IOHIDElement

    private final class Box<T> {
        let callback: T
        init(_ callback: T) { self.callback = callback }
    }

    /// Boxes per manager/device object, released in the object's cancel handler. Only touched on the
    /// controller's queue (registration and cancel handlers run there).
    private var boxes: [ObjectIdentifier: [Unmanaged<AnyObject>]] = [:]

    private func context<T>(_ callback: T, for object: AnyObject) -> UnsafeMutableRawPointer {
        let box = Unmanaged<AnyObject>.passRetained(Box(callback))
        boxes[ObjectIdentifier(object), default: []].append(box)
        return box.toOpaque()
    }

    private func releaseBoxes(of object: AnyObject) {
        boxes.removeValue(forKey: ObjectIdentifier(object))?.forEach { $0.release() }
    }

    private static func callback<T>(_ context: UnsafeMutableRawPointer?) -> T? {
        guard let context else { return nil }
        return (Unmanaged<AnyObject>.fromOpaque(context).takeUnretainedValue() as? Box<T>)?.callback
    }

    // MARK: manager

    func createManager(matching: [[String: Int]]) -> IOHIDManager {
        let m = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        IOHIDManagerSetDeviceMatchingMultiple(m, matching as CFArray)
        return m
    }

    func registerMatchingCallback(_ manager: IOHIDManager, _ callback: @escaping (IOHIDDevice) -> Void) {
        IOHIDManagerRegisterDeviceMatchingCallback(manager, { context, _, _, device in
            (IOKitHID.callback(context) as ((IOHIDDevice) -> Void)?)?(device)
        }, context(callback, for: manager))
    }

    func registerRemovalCallback(_ manager: IOHIDManager, _ callback: @escaping (IOHIDDevice) -> Void) {
        IOHIDManagerRegisterDeviceRemovalCallback(manager, { context, _, _, device in
            (IOKitHID.callback(context) as ((IOHIDDevice) -> Void)?)?(device)
        }, context(callback, for: manager))
    }

    func setDispatchQueue(_ manager: IOHIDManager, _ queue: DispatchQueue) { IOHIDManagerSetDispatchQueue(manager, queue) }

    func setCancelHandler(_ manager: IOHIDManager, _ handler: @escaping () -> Void) {
        IOHIDManagerSetCancelHandler(manager) { [self] in handler(); releaseBoxes(of: manager) }
    }

    func activate(_ manager: IOHIDManager) { IOHIDManagerActivate(manager) }
    func cancel(_ manager: IOHIDManager) { IOHIDManagerCancel(manager) }

    // MARK: properties

    func registryEntryID(_ device: IOHIDDevice) -> UInt64 {
        var id: UInt64 = 0
        IORegistryEntryGetRegistryEntryID(IOHIDDeviceGetService(device), &id)
        return id
    }

    func usagePairs(_ device: IOHIDDevice) -> [HeadsetUsagePair] {
        let pairs = IOHIDDeviceGetProperty(device, kIOHIDDeviceUsagePairsKey as CFString) as? [[String: Any]] ?? []
        return pairs.compactMap { p in
            guard let page = (p[kIOHIDDeviceUsagePageKey] as? NSNumber)?.uint32Value,
                  let usage = (p[kIOHIDDeviceUsageKey] as? NSNumber)?.uint32Value else { return nil }
            return HeadsetUsagePair(page: page, usage: usage)
        }
    }

    func productName(_ device: IOHIDDevice) -> String? {
        IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String
    }

    func elements(_ device: IOHIDDevice, page: UInt32) -> [IOHIDElement] {
        guard let array = IOHIDDeviceCopyMatchingElements(device, [kIOHIDElementUsagePageKey: Int(page)] as CFDictionary,
                                                          IOOptionBits(kIOHIDOptionsTypeNone)) else { return [] }
        return (0..<CFArrayGetCount(array)).map { unsafeBitCast(CFArrayGetValueAtIndex(array, $0), to: IOHIDElement.self) }
    }

    func kind(_ element: IOHIDElement) -> HeadsetHIDElementKind {
        switch IOHIDElementGetType(element) {
        case kIOHIDElementTypeInput_Button: return .inputButton
        case kIOHIDElementTypeInput_Misc: return .inputMisc
        case kIOHIDElementTypeOutput: return .output
        default: return .other
        }
    }

    func usage(_ element: IOHIDElement) -> UInt32 { IOHIDElementGetUsage(element) }
    func hasPreferredState(_ element: IOHIDElement) -> Bool { IOHIDElementHasPreferredState(element) }

    // MARK: device

    func createDevice(sameServiceAs device: IOHIDDevice) -> IOHIDDevice? {
        IOHIDDeviceCreate(kCFAllocatorDefault, IOHIDDeviceGetService(device))
    }

    func setInputValueMatching(_ device: IOHIDDevice, page: UInt32) {
        IOHIDDeviceSetInputValueMatching(device, [kIOHIDElementUsagePageKey: Int(page)] as CFDictionary)
    }

    func registerInputValueCallback(_ device: IOHIDDevice, _ callback: @escaping (HeadsetHIDValue) -> Void) {
        IOHIDDeviceRegisterInputValueCallback(device, { context, _, _, value in
            guard let cb = IOKitHID.callback(context) as ((HeadsetHIDValue) -> Void)? else { return }
            let element = IOHIDValueGetElement(value)
            var id: UInt64 = 0
            IORegistryEntryGetRegistryEntryID(IOHIDDeviceGetService(IOHIDElementGetDevice(element)), &id)
            cb(HeadsetHIDValue(registryEntryID: id, page: IOHIDElementGetUsagePage(element),
                               usage: IOHIDElementGetUsage(element), value: IOHIDValueGetIntegerValue(value)))
        }, context(callback, for: device))
    }

    func setDispatchQueue(_ device: IOHIDDevice, _ queue: DispatchQueue) { IOHIDDeviceSetDispatchQueue(device, queue) }
    func open(_ device: IOHIDDevice) -> Int32 { IOHIDDeviceOpen(device, IOOptionBits(kIOHIDOptionsTypeNone)) }

    func setCancelHandler(_ device: IOHIDDevice, _ handler: @escaping () -> Void) {
        IOHIDDeviceSetCancelHandler(device) { [self] in handler(); releaseBoxes(of: device) }
    }

    func activate(_ device: IOHIDDevice) { IOHIDDeviceActivate(device) }
    func close(_ device: IOHIDDevice) { IOHIDDeviceClose(device, IOOptionBits(kIOHIDOptionsTypeNone)) }
    func cancel(_ device: IOHIDDevice) { IOHIDDeviceCancel(device) }

    func setValue(_ device: IOHIDDevice, _ element: IOHIDElement, _ value: Int) -> Int32 {
        let v = IOHIDValueCreateWithIntegerValue(kCFAllocatorDefault, element, mach_absolute_time(), value)
        return IOHIDDeviceSetValue(device, element, v)
    }

    // MARK: Input Monitoring (#27)

    func listenAccess() -> HeadsetListenAccess {
        switch IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) {
        case kIOHIDAccessTypeGranted: return .granted
        case kIOHIDAccessTypeDenied: return .denied
        default: return .undetermined
        }
    }

    func requestListenAccess() -> Bool { IOHIDRequestAccess(kIOHIDRequestTypeListenEvent) }
}
