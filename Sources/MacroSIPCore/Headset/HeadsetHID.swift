// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation

/// The IOKit HID calls `HeadsetController` makes, one method per call. The app implements it with
/// IOKit (`IOKitHID`); the tests implement it with a model of IOKit that fails a test when one of
/// the rules below is broken. Both bugs the headset buttons had so far were about exactly these rules:
///
/// - A callback, dispatch queue or input value matching set on a device (or manager) that is already
///   activated or cancelled traps the process ("Device has already been activated/cancelled",
///   SIGTRAP). Devices the manager hands over are already activated (macOS 26/27).
/// - A manager's input value callback only delivers values of devices the manager opened itself
///   (`IOHIDManagerOpen`, which also opens keyboards and asks for Input Monitoring). So each device
///   gets its own object created from the service, opened and activated one by one.
/// - A device that matches several matching dictionaries arrives once per dictionary: several
///   objects for one service. Its registry entry ID tells them apart.
///
/// All calls happen on the controller's queue; callbacks arrive there too.
public protocol HeadsetHID: AnyObject {
    associatedtype Manager: AnyObject
    associatedtype Device: AnyObject
    associatedtype Element: AnyObject

    // Manager (enumeration only, never opened).
    func createManager(matching: [[String: Int]]) -> Manager
    func registerMatchingCallback(_ manager: Manager, _ callback: @escaping (Device) -> Void)
    func registerRemovalCallback(_ manager: Manager, _ callback: @escaping (Device) -> Void)
    func setDispatchQueue(_ manager: Manager, _ queue: DispatchQueue)
    func setCancelHandler(_ manager: Manager, _ handler: @escaping () -> Void)
    func activate(_ manager: Manager)
    func cancel(_ manager: Manager)

    // Properties of a device object and its elements.
    func registryEntryID(_ device: Device) -> UInt64
    /// The device's usage pairs (`kIOHIDDeviceUsagePairsKey`): every top-level collection of the service.
    func usagePairs(_ device: Device) -> [HeadsetUsagePair]
    func productName(_ device: Device) -> String?
    func elements(_ device: Device, page: UInt32) -> [Element]
    func kind(_ element: Element) -> HeadsetHIDElementKind
    func usage(_ element: Element) -> UInt32
    func hasPreferredState(_ element: Element) -> Bool

    // Our own device object for the service of a matched one.
    func createDevice(sameServiceAs device: Device) -> Device?
    func setInputValueMatching(_ device: Device, page: UInt32)
    func registerInputValueCallback(_ device: Device, _ callback: @escaping (HeadsetHIDValue) -> Void)
    func setDispatchQueue(_ device: Device, _ queue: DispatchQueue)
    /// kIOReturnSuccess (0) or an IOKit error (e.g. not permitted without Input Monitoring).
    func open(_ device: Device) -> Int32
    func setCancelHandler(_ device: Device, _ handler: @escaping () -> Void)
    func activate(_ device: Device)
    func close(_ device: Device)
    func cancel(_ device: Device)
    /// Writes an output element (LED); kIOReturnSuccess (0) or an IOKit error.
    func setValue(_ device: Device, _ element: Element, _ value: Int) -> Int32

    // Input Monitoring (#27).
    /// `IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)`: never prompts.
    func listenAccess() -> HeadsetListenAccess
    /// `IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)`: shows the system prompt when the user has not decided
    /// yet; true when access is granted.
    func requestListenAccess() -> Bool
}

/// Whether this process may open keyboard-like HID devices (System Settings › Privacy & Security › Input Monitoring).
public enum HeadsetListenAccess: Sendable, Equatable {
    case granted, denied, undetermined
}

/// One top-level collection of a HID device: usage page and usage.
public struct HeadsetUsagePair: Sendable, Equatable {
    public var page: UInt32
    public var usage: UInt32
    public init(page: UInt32, usage: UInt32) { self.page = page; self.usage = usage }
}

public enum HeadsetHIDElementKind: Sendable, Equatable {
    case inputButton, inputMisc, output, other
}

/// One input value: which device service sent it, and the element's usage and value.
public struct HeadsetHIDValue: Sendable, Equatable {
    public var registryEntryID: UInt64
    public var page: UInt32
    public var usage: UInt32
    public var value: Int

    public init(registryEntryID: UInt64, page: UInt32, usage: UInt32, value: Int) {
        self.registryEntryID = registryEntryID
        self.page = page
        self.usage = usage
        self.value = value
    }
}
