// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation
import os
import Testing
@testable import MacroSIPCore

// Lifecycle tests of the headset buttons (#7) against a model of IOKit HID. Virtual HID devices
// cannot be created without a restricted entitlement, so neither local runs nor CI can plug a fake
// headset into the real IOKit. The model encodes the IOKit rules we found the hard way and records a
// violation wherever real IOKit would trap or misbehave; every test ends with no violation.
// Limit: it checks our code against our understanding of IOKit; a change by Apple goes unnoticed.

/// A model of IOKit HID (see `HeadsetHID` for the rules).
final class FakeIOKit: HeadsetHID, @unchecked Sendable {
    static let notPermitted = Int32(bitPattern: 0xE000_02E2)   // kIOReturnNotPermitted
    static let notOpen = Int32(bitPattern: 0xE000_02CD)        // kIOReturnNotOpen

    final class Element: @unchecked Sendable {
        let page: UInt32, usage: UInt32
        let kind: HeadsetHIDElementKind
        let preferredState: Bool
        init(_ page: UInt32, _ usage: UInt32, _ kind: HeadsetHIDElementKind, preferredState: Bool = false) {
            self.page = page; self.usage = usage; self.kind = kind; self.preferredState = preferredState
        }
    }

    /// A plugged-in HID device (an IOService): its top-level collections and elements.
    final class Service: @unchecked Sendable {
        let id: UInt64
        let product: String?
        let collections: [(page: Int, usage: Int)]
        let elements: [Element]
        var openRefused = false
        var plugged = false
        var leds: [UInt32: Int] = [:]           // last value written per LED usage
        var ledWrites = 0
        init(id: UInt64, product: String?, collections: [(page: Int, usage: Int)], elements: [Element]) {
            self.id = id; self.product = product; self.collections = collections; self.elements = elements
        }
    }

    final class Manager: @unchecked Sendable {
        let matching: [[String: Int]]
        var onMatch: ((Device) -> Void)?
        var onRemove: ((Device) -> Void)?
        var queue: DispatchQueue?
        var cancelHandler: (() -> Void)?
        var activated = false, cancelled = false
        var objects: [Device] = []
        init(matching: [[String: Int]]) { self.matching = matching }
    }

    final class Device: @unchecked Sendable {
        let service: Service
        let fromManager: Bool
        var activated: Bool, cancelled = false, opened = false
        var queue: DispatchQueue?
        var callback: ((HeadsetHIDValue) -> Void)?
        var matchingPage: UInt32?
        var cancelHandler: (() -> Void)?
        init(service: Service, fromManager: Bool) {
            self.service = service
            self.fromManager = fromManager
            activated = fromManager             // the manager's objects come activated (macOS 26/27)
        }
    }

    private let lock = OSAllocatedUnfairLock()
    private var _violations: [String] = []
    private(set) var managers: [Manager] = []
    private(set) var ownDevices: [Device] = []
    private(set) var services: [Service] = []
    private(set) var deliveredValues = 0
    /// Input Monitoring for this process (#27). Granted by default, so the older tests behave as before.
    var access: HeadsetListenAccess = .granted
    /// What the user answers when the system prompt appears.
    var accessAfterPrompt: HeadsetListenAccess = .granted
    private(set) var prompts = 0

    var violations: [String] { lock.withLockUnchecked { _violations } }

    private func violation(_ text: String) { lock.withLockUnchecked { _violations.append(text) } }

    // MARK: test controls (any thread)

    func plug(_ service: Service) {
        let actives: [Manager] = lock.withLockUnchecked {
            service.plugged = true
            if !services.contains(where: { $0 === service }) { services.append(service) }
            return managers.filter { $0.activated && !$0.cancelled }
        }
        for m in actives { match(service, on: m) }
    }

    func unplug(_ service: Service) {
        let removals: [(Manager, Device)] = lock.withLockUnchecked {
            service.plugged = false
            return managers.filter { $0.activated && !$0.cancelled }
                .flatMap { m in m.objects.filter { $0.service === service }.map { (m, $0) } }
        }
        for (m, d) in removals {
            m.queue?.async { [weak self] in
                guard let self, !self.lock.withLockUnchecked({ m.cancelled }) else { return }
                m.onRemove?(d)
            }
        }
    }

    /// The headset sends an input value: every object of the service that is opened, activated, not
    /// cancelled and has an input value callback (with a matching page) receives it on its queue.
    func send(_ service: Service, page: UInt32 = 0x0B, usage: UInt32, value: Int) {
        let targets: [Device] = lock.withLockUnchecked {
            (managers.flatMap(\.objects) + ownDevices).filter {
                $0.service === service && service.plugged && $0.opened && $0.activated && !$0.cancelled
                    && $0.callback != nil && ($0.matchingPage == nil || $0.matchingPage == page)
            }
        }
        for d in targets {
            let v = HeadsetHIDValue(registryEntryID: service.id, page: page, usage: usage, value: value)
            d.queue?.async { [weak self] in
                self?.countDelivery()
                d.callback?(v)
            }
        }
    }

    private func countDelivery() { lock.withLockUnchecked { deliveredValues += 1 } }

    /// A matching callback that IOKit had queued before the manager was cancelled.
    func deliverLateMatch(_ service: Service, to m: Manager) {
        let d = Device(service: service, fromManager: true)
        m.queue?.async { m.onMatch?(d) }
    }

    private func match(_ service: Service, on m: Manager) {
        // One object per matching dictionary the device fits: a composite device arrives twice.
        for dict in m.matching where Self.fits(service, dict) {
            let d = Device(service: service, fromManager: true)
            lock.withLockUnchecked { m.objects.append(d) }
            m.queue?.async { [weak self] in
                guard let self, !self.lock.withLockUnchecked({ m.cancelled }) else { return }
                m.onMatch?(d)
            }
        }
    }

    private static func fits(_ s: Service, _ dict: [String: Int]) -> Bool {
        s.collections.contains { c in
            dict["DeviceUsagePage"].map { $0 == c.page } ?? true && dict["DeviceUsage"].map { $0 == c.usage } ?? true
        }
    }

    // MARK: HeadsetHID: manager

    func createManager(matching: [[String: Int]]) -> Manager {
        let m = Manager(matching: matching)
        lock.withLockUnchecked { managers.append(m) }
        return m
    }

    private func checkConfigurable(_ m: Manager, _ call: String) {
        if lock.withLockUnchecked({ m.activated || m.cancelled }) { violation("\(call) on an activated/cancelled manager (IOKit traps)") }
    }

    func registerMatchingCallback(_ manager: Manager, _ callback: @escaping (Device) -> Void) {
        checkConfigurable(manager, "IOHIDManagerRegisterDeviceMatchingCallback")
        manager.onMatch = callback
    }

    func registerRemovalCallback(_ manager: Manager, _ callback: @escaping (Device) -> Void) {
        checkConfigurable(manager, "IOHIDManagerRegisterDeviceRemovalCallback")
        manager.onRemove = callback
    }

    func setDispatchQueue(_ manager: Manager, _ queue: DispatchQueue) {
        checkConfigurable(manager, "IOHIDManagerSetDispatchQueue")
        manager.queue = queue
    }

    func setCancelHandler(_ manager: Manager, _ handler: @escaping () -> Void) {
        checkConfigurable(manager, "IOHIDManagerSetCancelHandler")
        manager.cancelHandler = handler
    }

    func activate(_ manager: Manager) {
        let plugged: [Service] = lock.withLockUnchecked {
            if manager.activated || manager.cancelled { _violations.append("IOHIDManagerActivate twice or after cancel") }
            if manager.queue == nil { _violations.append("IOHIDManagerActivate without a dispatch queue") }
            manager.activated = true
            return services.filter(\.plugged)
        }
        for s in plugged { match(s, on: manager) }
    }

    func cancel(_ manager: Manager) {
        let handler: (() -> Void)? = lock.withLockUnchecked {
            if manager.cancelled { _violations.append("IOHIDManagerCancel twice") }
            manager.cancelled = true
            return manager.cancelHandler
        }
        if let handler { manager.queue?.async { handler() } }
    }

    // MARK: HeadsetHID: properties

    func registryEntryID(_ device: Device) -> UInt64 { device.service.id }
    func usagePairs(_ device: Device) -> [HeadsetUsagePair] {
        device.service.collections.map { HeadsetUsagePair(page: UInt32($0.page), usage: UInt32($0.usage)) }
    }
    func listenAccess() -> HeadsetListenAccess { lock.withLockUnchecked { access } }
    func requestListenAccess() -> Bool {
        lock.withLockUnchecked {
            if access == .undetermined { prompts += 1; access = accessAfterPrompt }
            return access == .granted
        }
    }
    func productName(_ device: Device) -> String? { device.service.product }
    func elements(_ device: Device, page: UInt32) -> [Element] { device.service.elements.filter { $0.page == page } }
    func kind(_ element: Element) -> HeadsetHIDElementKind { element.kind }
    func usage(_ element: Element) -> UInt32 { element.usage }
    func hasPreferredState(_ element: Element) -> Bool { element.preferredState }

    // MARK: HeadsetHID: device

    func createDevice(sameServiceAs device: Device) -> Device? {
        guard device.service.plugged else { return nil }
        let d = Device(service: device.service, fromManager: false)
        lock.withLockUnchecked { ownDevices.append(d) }
        return d
    }

    private func checkConfigurable(_ d: Device, _ call: String) {
        if lock.withLockUnchecked({ d.activated || d.cancelled }) {
            violation("\(call) on an activated/cancelled device\(d.fromManager ? " (the manager's object)" : "") (IOKit traps, #14)")
        }
    }

    func setInputValueMatching(_ device: Device, page: UInt32) {
        checkConfigurable(device, "IOHIDDeviceSetInputValueMatching")
        device.matchingPage = page
    }

    func registerInputValueCallback(_ device: Device, _ callback: @escaping (HeadsetHIDValue) -> Void) {
        checkConfigurable(device, "IOHIDDeviceRegisterInputValueCallback")
        lock.withLockUnchecked { device.callback = callback }
    }

    func setDispatchQueue(_ device: Device, _ queue: DispatchQueue) {
        checkConfigurable(device, "IOHIDDeviceSetDispatchQueue")
        device.queue = queue
    }

    func open(_ device: Device) -> Int32 {
        lock.withLockUnchecked {
            if device.cancelled { _violations.append("IOHIDDeviceOpen after cancel") }
            if device.service.openRefused { return Self.notPermitted }
            // Opening a keyboard-like device without Input Monitoring makes macOS prompt (#27).
            if HeadsetController<FakeIOKit>.needsInputMonitoring(device.service.collections.map { HeadsetUsagePair(page: UInt32($0.page), usage: UInt32($0.usage)) }),
               access != .granted {
                _violations.append("IOHIDDeviceOpen of a keyboard-like device without Input Monitoring (macOS prompts)")
                if access == .denied { return Self.notPermitted }
            }
            device.opened = true
            return 0
        }
    }

    func setCancelHandler(_ device: Device, _ handler: @escaping () -> Void) {
        checkConfigurable(device, "IOHIDDeviceSetCancelHandler")
        device.cancelHandler = handler
    }

    func activate(_ device: Device) {
        lock.withLockUnchecked {
            if device.activated || device.cancelled { _violations.append("IOHIDDeviceActivate twice or after cancel") }
            if device.queue == nil { _violations.append("IOHIDDeviceActivate without a dispatch queue") }
            device.activated = true
        }
    }

    func close(_ device: Device) {
        lock.withLockUnchecked {
            if !device.opened { _violations.append("IOHIDDeviceClose of a device that is not open") }
            device.opened = false
        }
    }

    func cancel(_ device: Device) {
        let handler: (() -> Void)? = lock.withLockUnchecked {
            if device.cancelled { _violations.append("IOHIDDeviceCancel twice") }
            if !device.activated { _violations.append("IOHIDDeviceCancel of a device never activated") }
            device.cancelled = true
            return device.cancelHandler
        }
        if let handler { device.queue?.async { handler() } }
    }

    func setValue(_ device: Device, _ element: Element, _ value: Int) -> Int32 {
        lock.withLockUnchecked {
            guard device.opened, device.activated, !device.cancelled, device.service.plugged else { return Self.notOpen }
            device.service.leds[element.usage] = value
            device.service.ledWrites += 1
            return 0
        }
    }

    // MARK: inspection

    /// Our own device objects of a service that are still live (opened, activated, not cancelled).
    func liveDevices(of service: Service) -> Int {
        lock.withLockUnchecked { ownDevices.filter { $0.service === service && $0.opened && $0.activated && !$0.cancelled }.count }
    }

    /// Our own device objects that were activated and never cancelled.
    var leakedDevices: Int { lock.withLockUnchecked { ownDevices.filter { $0.activated && !$0.cancelled }.count } }
}

// MARK: - Devices

enum TestHeadsets {
    typealias E = FakeIOKit.Element
    static var leds: [E] { [E(0x08, 0x17, .output), E(0x08, 0x18, .output), E(0x08, 0x09, .output)] }

    /// Jabra Engage 75 (DECT base, USB): Telephony Headset collection plus a Consumer Control collection,
    /// so it fits both matching dictionaries. Hook switch reports a level, LEDs Off-Hook/Ring/Mute.
    static func engage75(id: UInt64 = 0x1001) -> FakeIOKit.Service {
        FakeIOKit.Service(id: id, product: " Jabra Engage 75 ", collections: [(0x0B, 0x05), (0x0C, 0x01)],
                          elements: [E(0x0B, 0x20, .inputButton), E(0x0B, 0x2F, .inputButton), E(0x0B, 0x21, .inputButton),
                                     E(0x0B, 0x24, .inputButton), E(0x0B, 0x26, .inputButton), E(0x0C, 0xE9, .inputButton)] + leds)
    }

    /// A headset whose hook is a button (preferred state), Telephony page only, without LEDs.
    static func momentaryNoLEDs(id: UInt64 = 0x2001) -> FakeIOKit.Service {
        FakeIOKit.Service(id: id, product: "Button Headset", collections: [(0x0B, 0x05)],
                          elements: [E(0x0B, 0x20, .inputButton, preferredState: true), E(0x0B, 0x2F, .inputButton)])
    }

    /// Telephony page only, a hook switch, with LEDs.
    static func telephonyOnly(id: UInt64 = 0x3001, name: String = "Desk Handset") -> FakeIOKit.Service {
        FakeIOKit.Service(id: id, product: name, collections: [(0x0B, 0x01)],
                          elements: [E(0x0B, 0x20, .inputMisc), E(0x0B, 0x2F, .inputButton)] + leds)
    }

    /// Telephony controls only inside a Consumer Control collection.
    static func telephonyInConsumer(id: UInt64 = 0x4001) -> FakeIOKit.Service {
        FakeIOKit.Service(id: id, product: "Consumer Headset", collections: [(0x0C, 0x01)],
                          elements: [E(0x0C, 0xE9, .inputButton), E(0x0B, 0x20, .inputButton, preferredState: true), E(0x0B, 0x2F, .inputButton)])
    }

    /// A keyboard's media keys: Consumer Control without telephony elements.
    /// A keyboard with call keys: Keyboard and Telephony collections in one service (#27: needs Input Monitoring).
    static func keyboardWithPhoneKeys(id: UInt64 = 0x6001) -> FakeIOKit.Service {
        FakeIOKit.Service(id: id, product: "Phone Keyboard", collections: [(0x01, 0x06), (0x0B, 0x01)],
                          elements: [E(0x0B, 0x20, .inputButton, preferredState: true), E(0x0B, 0x2F, .inputButton)])
    }

    static func mediaKeys(id: UInt64 = 0x5001) -> FakeIOKit.Service {
        FakeIOKit.Service(id: id, product: "Keyboard", collections: [(0x0C, 0x01)],
                          elements: [E(0x0C, 0xE9, .inputButton), E(0x0C, 0xEA, .inputButton), E(0x0C, 0xCD, .inputButton)])
    }
}

// MARK: - Harness

/// Events and device names the controller hands to the main actor, plus a settable clock.
final class HeadsetHarness: @unchecked Sendable {
    let hid = FakeIOKit()
    private let lock = OSAllocatedUnfairLock()
    private var _events: [HeadsetEvent] = []
    private var _names: [String?] = []
    private var _waiting: [String?] = []
    private var _logs: [String] = []
    private var _now: TimeInterval = 1000
    private(set) var controller: HeadsetController<FakeIOKit>!

    init() {
        controller = HeadsetController(
            hid: hid,
            log: { [weak self] _, text in self?.record(log: text) },
            now: { [weak self] in self?.currentTime() ?? 0 },
            handler: { [weak self] e in self?.record(event: e) },
            deviceChanged: { [weak self] n in self?.record(name: n) },
            permissionChanged: { [weak self] w in self?.record(waiting: w) })
    }

    /// The device names reported as waiting for Input Monitoring, in order (#27).
    var waiting: [String?] { lock.withLockUnchecked { _waiting } }
    private func record(waiting w: String?) { lock.withLockUnchecked { _waiting.append(w) } }

    var events: [HeadsetEvent] { lock.withLockUnchecked { _events } }
    var names: [String?] { lock.withLockUnchecked { _names } }
    var logs: [String] { lock.withLockUnchecked { _logs } }
    func advance(_ seconds: TimeInterval) { lock.withLockUnchecked { _now += seconds } }
    private func record(log text: String) { lock.withLockUnchecked { _logs.append(text) } }
    private func record(event e: HeadsetEvent) { lock.withLockUnchecked { _events.append(e) } }
    private func record(name n: String?) { lock.withLockUnchecked { _names.append(n) } }
    private func currentTime() -> TimeInterval { lock.withLockUnchecked { _now } }

    /// Lets everything queued run: the controller's queue (twice: callbacks queue more work) and then
    /// the main queue, where events and device names are delivered.
    func settle() async {
        controller.flush()
        controller.flush()
        await MainActor.run {}
    }

    func press(_ s: FakeIOKit.Service, _ usage: UInt32, _ value: Int) async {
        hid.send(s, usage: usage, value: value)
        await settle()
    }
}

@Suite("Headset buttons: IOKit lifecycle (model)", .serialized)
struct HeadsetControllerTests {
    typealias D = HeadsetReportDecoder

    /// The Engage 75 arrives twice from the manager (Telephony and Consumer Control): one device,
    /// opened once through its own object, each value once, the level hook gives off-hook/on-hook.
    @Test func compositeDeviceIsOneDevice() async {
        let h = HeadsetHarness()
        let engage = TestHeadsets.engage75()
        h.hid.plug(engage)
        h.controller.start()
        await h.settle()
        #expect(h.names == ["Jabra Engage 75"])
        #expect(h.hid.liveDevices(of: engage) == 1)
        #expect(h.hid.managers.first?.objects.count == 2)          // two objects for one service

        await h.press(engage, D.hookSwitch, 1)
        h.advance(2)
        await h.press(engage, D.hookSwitch, 0)
        await h.press(engage, D.phoneMute, 1)
        await h.press(engage, D.phoneMute, 0)
        #expect(h.events == [.offHook, .onHook, .mute])
        #expect(h.hid.deliveredValues == 4)                         // each value once, not twice

        h.controller.stop()
        await h.settle()
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
        #expect(h.hid.leakedDevices == 0)
    }

    /// Values reach only our own opened object: the manager's objects (activated, never opened) get none,
    /// which is why a manager input value callback stayed silent in 26.3.2.
    @Test func managerObjectsReceiveNothing() async {
        let h = HeadsetHarness()
        let s = TestHeadsets.telephonyOnly()
        h.hid.plug(s)
        h.controller.start()
        await h.settle()
        await h.press(s, D.phoneMute, 1)
        #expect(h.events == [.mute])
        #expect(h.hid.managers.first?.objects.allSatisfy { !$0.opened && $0.callback == nil } == true)
        h.controller.stop()
        await h.settle()
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
    }

    /// A hook button (preferred state): each press is one hookPress, releases do nothing. No LEDs: nothing written.
    @Test func momentaryHookWithoutLEDs() async {
        let h = HeadsetHarness()
        let s = TestHeadsets.momentaryNoLEDs()
        h.hid.plug(s)
        h.controller.start()
        await h.settle()
        for _ in 0..<2 {
            await h.press(s, D.hookSwitch, 1)
            h.advance(0.1)
            await h.press(s, D.hookSwitch, 0)
            h.advance(2)
        }
        #expect(h.events == [.hookPress, .hookPress])
        h.controller.setIndicators(HeadsetIndicators(offHook: true, ring: false, mute: true))
        await h.settle()
        #expect(s.ledWrites == 0)
        #expect(!h.logs.contains { $0.contains("refused") })
        h.controller.stop()
        await h.settle()
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
    }

    /// A device that says "switch" but releases within the press window is a button from then on.
    @Test func levelHookThatActsLikeAButton() async {
        let h = HeadsetHarness()
        let s = TestHeadsets.telephonyOnly()
        h.hid.plug(s)
        h.controller.start()
        await h.settle()
        await h.press(s, D.hookSwitch, 1)
        h.advance(0.1)
        await h.press(s, D.hookSwitch, 0)       // within pressWindow: learned as a button, no hang-up
        h.advance(2)
        await h.press(s, D.hookSwitch, 1)
        h.advance(0.1)
        await h.press(s, D.hookSwitch, 0)
        #expect(h.events == [.offHook, .hookPress])
        h.controller.stop()
        await h.settle()
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
    }

    /// LEDs: the current state is written when a device connects and on every change, only changed LEDs;
    /// stop switches them off.
    @Test func ledsFollowTheCallState() async {
        let h = HeadsetHarness()
        let s = TestHeadsets.engage75()
        h.controller.setIndicators(HeadsetIndicators(offHook: false, ring: true, mute: false))
        h.hid.plug(s)
        h.controller.start()
        await h.settle()
        #expect(s.leds == [0x17: 0, 0x18: 1, 0x09: 0])
        let before = s.ledWrites
        h.controller.setIndicators(HeadsetIndicators(offHook: true, ring: false, mute: false))
        await h.settle()
        #expect(s.leds == [0x17: 1, 0x18: 0, 0x09: 0])
        #expect(s.ledWrites == before + 2)                          // mute unchanged, not written again
        h.controller.setIndicators(HeadsetIndicators(offHook: true, ring: false, mute: false))
        await h.settle()
        #expect(s.ledWrites == before + 2)                          // same state: nothing written
        h.controller.stop()
        await h.settle()
        #expect(s.leds == [0x17: 0, 0x18: 0, 0x09: 0])
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
    }

    /// Telephony controls only inside a Consumer Control collection: used. A keyboard's media keys
    /// (Consumer Control without telephony elements): ignored, never opened.
    @Test func consumerControlCollections() async {
        let h = HeadsetHarness()
        let headset = TestHeadsets.telephonyInConsumer()
        let keys = TestHeadsets.mediaKeys()
        h.hid.plug(keys)
        h.hid.plug(headset)
        h.controller.start()
        await h.settle()
        #expect(h.names == ["Consumer Headset"])
        #expect(h.hid.liveDevices(of: headset) == 1)
        #expect(h.hid.ownDevices.allSatisfy { $0.service !== keys })
        await h.press(headset, D.hookSwitch, 1)
        #expect(h.events == [.hookPress])
        h.controller.stop()
        await h.settle()
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
    }

    /// macOS refuses to open the device (Input Monitoring): logged, ignored, never activated, no name shown.
    @Test func openRefused() async {
        let h = HeadsetHarness()
        let s = TestHeadsets.telephonyInConsumer()
        s.openRefused = true
        h.hid.plug(s)
        h.controller.start()
        await h.settle()
        #expect(h.names.isEmpty)
        #expect(h.logs.contains { $0.contains("cannot open Consumer Headset (0xe00002e2)") })
        #expect(h.hid.ownDevices.allSatisfy { !$0.activated })
        await h.press(s, D.hookSwitch, 1)
        #expect(h.events.isEmpty)
        h.controller.stop()
        await h.settle()
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
    }

    /// Unplug releases the device (closed, cancelled, name cleared); values after that are ignored;
    /// plugging it in again works.
    @Test func plugUnplugReplug() async {
        let h = HeadsetHarness()
        let s = TestHeadsets.engage75()
        h.controller.start()
        await h.settle()
        #expect(h.names.isEmpty)
        h.hid.plug(s)
        await h.settle()
        #expect(h.names == ["Jabra Engage 75"])
        h.hid.unplug(s)
        await h.settle()
        #expect(h.names == ["Jabra Engage 75", nil])
        #expect(h.hid.liveDevices(of: s) == 0)
        #expect(h.hid.leakedDevices == 0)
        await h.press(s, D.phoneMute, 1)
        #expect(h.events.isEmpty)
        h.hid.plug(s)
        await h.settle()
        #expect(h.names == ["Jabra Engage 75", nil, "Jabra Engage 75"])
        await h.press(s, D.phoneMute, 1)
        #expect(h.events == [.mute])
        h.controller.stop()
        await h.settle()
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
    }

    /// stop() and start() again: a new manager, no callback registered on the old (activated) one,
    /// the devices found again; repeated stop/start does not leak device objects.
    @Test func stopAndStartAgain() async {
        let h = HeadsetHarness()
        let s = TestHeadsets.engage75()
        h.hid.plug(s)
        for round in 1...3 {
            h.controller.start()
            h.controller.start()                                    // a second start is a no-op
            await h.settle()
            await h.press(s, D.phoneMute, 1)
            #expect(h.events.count == round)
            h.controller.stop()
            h.controller.stop()                                     // a second stop is a no-op
            await h.settle()
            #expect(h.hid.liveDevices(of: s) == 0)
        }
        #expect(h.hid.managers.count == 3)
        #expect(h.hid.managers.allSatisfy { $0.cancelled })
        #expect(h.hid.leakedDevices == 0)
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
    }

    /// Quit with a device connected: stop() releases everything; a matching callback IOKit had already
    /// queued arrives after the cancel and is ignored (no device object created, nothing traps).
    @Test func quitWithDevicesConnected() async {
        let h = HeadsetHarness()
        let s = TestHeadsets.engage75()
        h.hid.plug(s)
        h.controller.start()
        await h.settle()
        let m = h.hid.managers[0]
        h.controller.stop()
        h.hid.deliverLateMatch(s, to: m)
        await h.settle()
        #expect(h.hid.ownDevices.count == 1)
        #expect(h.hid.leakedDevices == 0)
        #expect(s.leds.values.allSatisfy { $0 == 0 })
        #expect(h.names.last == .some(nil))
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
    }

    /// Several headsets: each works, LEDs go to all, the first one's name is shown until it leaves.
    @Test func severalHeadsets() async {
        let h = HeadsetHarness()
        let a = TestHeadsets.engage75()
        let b = TestHeadsets.telephonyOnly(id: 0x3002, name: "Second Handset")
        h.hid.plug(a)
        h.controller.start()
        await h.settle()
        h.hid.plug(b)
        await h.settle()
        #expect(h.names.last == "Jabra Engage 75")
        await h.press(a, D.phoneMute, 1)
        await h.press(b, D.redial, 1)
        #expect(h.events == [.mute, .redial])
        h.controller.setIndicators(HeadsetIndicators(offHook: true, ring: false, mute: false))
        await h.settle()
        #expect(a.leds[0x17] == 1 && b.leds[0x17] == 1)
        h.hid.unplug(a)
        await h.settle()
        #expect(h.names.last == "Second Handset")
        await h.press(b, D.drop, 1)
        #expect(h.events == [.mute, .redial, .drop])
        h.controller.stop()
        await h.settle()
        #expect(h.hid.leakedDevices == 0)
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
    }

    /// The model catches the 26.3.1 crash: a callback registered on the manager's (activated) object traps.
    @Test func modelCatchesCallbackOnActivatedDevice() {
        let hid = FakeIOKit()
        let s = TestHeadsets.engage75()
        let managersObject = FakeIOKit.Device(service: s, fromManager: true)
        hid.registerInputValueCallback(managersObject) { _ in }
        #expect(hid.violations.count == 1)
        #expect(hid.violations.first?.contains("#14") == true)
    }
}

// MARK: - Input Monitoring (#27)

/// Never trigger the Input Monitoring prompt by surprise: keyboard-like devices (Keyboard, Keypad or Consumer
/// Control usage pairs) are opened only once the permission is granted; the prompt comes only from `requestAccess()`.
@Suite("Headset buttons: Input Monitoring")
struct HeadsetInputMonitoringTests {
    typealias Controller = HeadsetController<FakeIOKit>

    @Test func keyboardLikePairs() {
        func pairs(_ p: [(UInt32, UInt32)]) -> [HeadsetUsagePair] { p.map { HeadsetUsagePair(page: $0.0, usage: $0.1) } }
        #expect(Controller.needsInputMonitoring(pairs([(0x0C, 0x01)])))
        // A Telephony collection next to Consumer Control (Jabra Engage 75) opens without it: seen on a Mac where
        // Input Monitoring was denied for MacroSIP and the headset still opened.
        #expect(!Controller.needsInputMonitoring(pairs([(0x0B, 0x05), (0x0C, 0x01)])))
        #expect(Controller.needsInputMonitoring(pairs([(0x0B, 0x05), (0x01, 0x06)])))
        #expect(Controller.needsInputMonitoring(pairs([(0x01, 0x06)])))
        #expect(Controller.needsInputMonitoring(pairs([(0x01, 0x07)])))
        #expect(!Controller.needsInputMonitoring(pairs([(0x0B, 0x05)])))
        #expect(!Controller.needsInputMonitoring(pairs([(0x0B, 0x01), (0xFF00, 0x05)])))
    }

    @Test func keyboardLikeDeviceWaitsWithoutPrompt() async {
        let h = HeadsetHarness()
        h.hid.access = .undetermined
        let s = TestHeadsets.keyboardWithPhoneKeys()
        h.hid.plug(s)
        h.controller.start()
        await h.settle()
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
        #expect(h.hid.prompts == 0)
        #expect(h.hid.ownDevices.allSatisfy { !$0.opened })
        #expect(h.names.isEmpty)
        #expect(h.waiting.last == "Phone Keyboard")
        #expect(h.logs.contains { $0.contains("Phone Keyboard needs Input Monitoring") })
        await h.press(s, HeadsetReportDecoder.hookSwitch, 1)
        #expect(h.events.isEmpty)
    }

    @Test func pureTelephonyDeviceOpensWithoutPermission() async {
        let h = HeadsetHarness()
        h.hid.access = .undetermined
        let s = TestHeadsets.telephonyOnly()
        h.hid.plug(s)
        h.controller.start()
        await h.settle()
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
        #expect(h.names.last == "Desk Handset")
        #expect(h.waiting.allSatisfy { $0 == nil })
    }

    @Test func requestPromptsOnceAndOpensTheWaitingDevice() async {
        let h = HeadsetHarness()
        h.hid.access = .undetermined
        h.hid.accessAfterPrompt = .granted
        let s = TestHeadsets.keyboardWithPhoneKeys()
        h.hid.plug(s)
        h.controller.start()
        await h.settle()
        h.controller.requestAccess()
        await h.settle()
        await h.settle()
        #expect(h.hid.prompts == 1)
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
        #expect(h.names.last == "Phone Keyboard")
        #expect(h.waiting.last == .some(nil))
        await h.press(s, HeadsetReportDecoder.hookSwitch, 1)
        #expect(h.events == [.hookPress])
    }

    @Test func grantInSystemSettingsIsPickedUpByRecheck() async {
        let h = HeadsetHarness()
        h.hid.access = .denied
        let s = TestHeadsets.keyboardWithPhoneKeys()
        h.hid.plug(s)
        h.controller.start()
        await h.settle()
        #expect(h.waiting.last == "Phone Keyboard")
        h.controller.requestAccess()            // denied: no prompt (the app opens System Settings instead)
        await h.settle()
        #expect(h.hid.prompts == 0)
        h.controller.recheckAccess()            // still denied: nothing happens
        await h.settle()
        #expect(h.names.isEmpty)
        h.hid.access = .granted                 // the user switched it on in System Settings
        h.controller.recheckAccess()
        await h.settle()
        await h.settle()
        #expect(h.names.last == "Phone Keyboard")
        #expect(h.waiting.last == .some(nil))
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
    }

    @Test func unplugClearsTheWaitingDevice() async {
        let h = HeadsetHarness()
        h.hid.access = .undetermined
        let s = TestHeadsets.telephonyInConsumer()
        h.hid.plug(s)
        h.controller.start()
        await h.settle()
        #expect(h.waiting.last == "Consumer Headset")
        h.hid.unplug(s)
        await h.settle()
        #expect(h.waiting.last == .some(nil))
    }

    @Test func engage75OpensWithoutPermission() async {
        let h = HeadsetHarness()
        h.hid.access = .denied
        let s = TestHeadsets.engage75()
        h.hid.plug(s)
        h.controller.start()
        await h.settle()
        #expect(h.names.last == "Jabra Engage 75")
        #expect(h.waiting.allSatisfy { $0 == nil })
        #expect(h.hid.violations.isEmpty, "\(h.hid.violations)")
    }

    @Test func grantedAccessOpensAsBefore() async {
        let h = HeadsetHarness()
        let s = TestHeadsets.keyboardWithPhoneKeys()
        h.hid.plug(s)
        h.controller.start()
        await h.settle()
        #expect(h.names.last == "Phone Keyboard")
        #expect(h.waiting.allSatisfy { $0 == nil })
        #expect(h.hid.violations.isEmpty)
    }
}
