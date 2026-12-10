// Copyright © 2026 Volker Kettenbach (ktnbch). Part of the fork kettenbach-it/MacroSIP of HSMM/MacroSIP.
// SPDX-License-Identifier: GPL-2.0-or-later

import Foundation

/// Call-control buttons of USB (and other HID) headsets: answer, hang up, mute, redial, and the
/// Off-Hook / Ring / Mute LEDs written back so the headset shows the call state. The app uses it with
/// IOKit (`HeadsetButtons` = `HeadsetController<IOKitHID>`); tests use a model of IOKit.
///
/// Devices: every HID device whose top-level collection is on the Telephony page (Headset 0x05,
/// Telephony 0x01, Handset 0x04, ...) and Consumer Control devices (0x0C/0x01) that carry Telephony
/// elements; a Consumer Control collection without them (a keyboard's media keys, the 3.5 mm jack's
/// "Headset") is ignored. The manager only enumerates (never opened, which would open keyboards too
/// and ask for Input Monitoring); each telephony device gets its own device object created from the
/// service, whose input value callback and queue are set before it is activated. A device that
/// matches both the Telephony and the Consumer Control criteria arrives twice from the manager (two
/// objects for one service), so devices are keyed by their registry entry ID.
///
/// Input Monitoring (#27): opening a keyboard-like device (a Keyboard or Keypad collection, or Consumer
/// Control without a Telephony collection, `needsInputMonitoring`) makes macOS show the Input Monitoring prompt. Such a device is
/// opened only once the permission is granted (`listenAccess`, which never prompts); until then it is
/// reported through `permissionChanged` and left closed. The prompt comes only from `requestAccess()`
/// (Settings › Audio, "Allow…"); `recheckAccess()` picks up a grant made in System Settings. A device
/// with only Telephony-page collections opens without a permission. Everything HID does happens on `queue`; events reach the main actor through
/// `handler`. Bluetooth headsets whose buttons speak HFP (AT commands) are not HID telephony devices.
public final class HeadsetController<HID: HeadsetHID>: @unchecked Sendable {
    public typealias Handler = @MainActor @Sendable (HeadsetEvent) -> Void
    public typealias DeviceHandler = @MainActor @Sendable (String?) -> Void
    /// Name of a headset left closed until Input Monitoring is granted; nil = none (#27).
    public typealias PermissionHandler = @MainActor @Sendable (String?) -> Void
    public enum LogLevel: Sendable { case debug, info, error }
    public typealias Log = @Sendable (LogLevel, String) -> Void

    public static var ledPage: UInt32 { 0x08 }
    public static var ledMute: UInt32 { 0x09 }
    public static var ledOffHook: UInt32 { 0x17 }
    public static var ledRing: UInt32 { 0x18 }
    public static var consumerPage: UInt32 { 0x0C }

    private struct Device {
        let ref: HID.Device                     // our own object for the service (not the manager's)
        let name: String
        var decoder: HeadsetReportDecoder
        let leds: [UInt32: HID.Element]         // LED usage -> output element
        var written: HeadsetIndicators?
        var writeFailed = false
    }

    private let hid: HID
    private let queue = DispatchQueue(label: "com.hsmm.macrosip.headset-buttons")
    private let handler: Handler
    private let deviceHandler: DeviceHandler
    private let permissionHandler: PermissionHandler?
    private let log: Log
    private let now: @Sendable () -> TimeInterval
    // Queue-confined state.
    private var manager: HID.Manager?
    private var devices: [UInt64: Device] = [:]     // registry entry ID of the service -> device
    private var order: [UInt64] = []
    private var desired = HeadsetIndicators()
    private var waiting: [UInt64: String] = [:]     // keyboard-like devices left closed until Input Monitoring is granted
    private var waitingOrder: [UInt64] = []

    public init(hid: HID, log: @escaping Log,
                now: @escaping @Sendable () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
                handler: @escaping Handler, deviceChanged: @escaping DeviceHandler,
                permissionChanged: PermissionHandler? = nil) {
        self.hid = hid
        self.log = log
        self.now = now
        self.handler = handler
        self.deviceHandler = deviceChanged
        self.permissionHandler = permissionChanged
    }

    /// Keyboard (0x01/0x06) or Keypad (0x01/0x07), or Consumer Control (0x0C/0x01) without a Telephony-page
    /// collection: macOS may ask for Input Monitoring when such a device is opened. A Consumer Control collection
    /// next to a Telephony one (Jabra Engage 75) opens without it: seen on a Mac where Input Monitoring was denied
    /// for MacroSIP and the headset still opened.
    public static func needsInputMonitoring(_ pairs: [HeadsetUsagePair]) -> Bool {
        let keyboard = pairs.contains { $0.page == 0x01 && ($0.usage == 0x06 || $0.usage == 0x07) }
        let consumer = pairs.contains { $0.page == consumerPage && $0.usage == 0x01 }
        let telephony = pairs.contains { $0.page == HeadsetReportDecoder.telephonyPage }
        return keyboard || (consumer && !telephony)
    }

    // MARK: - Lifecycle

    /// Starts matching. Devices already plugged in arrive through the matching callback right away.
    public func start() {
        queue.async { [self] in
            guard manager == nil else { return }
            log(.info, "headset buttons: Input Monitoring \(Self.describe(hid.listenAccess()))")
            startMatching()
        }
    }

    private static func describe(_ access: HeadsetListenAccess) -> String {
        switch access {
        case .granted: return "granted"
        case .denied: return "denied"
        case .undetermined: return "not decided yet"
        }
    }

    /// Creates and activates the manager; devices already plugged in arrive through the matching callback (queue).
    private func startMatching() {
        let m = hid.createManager(matching: [
            ["DeviceUsagePage": Int(HeadsetReportDecoder.telephonyPage)],
            ["DeviceUsagePage": Int(Self.consumerPage), "DeviceUsage": 0x01],
        ])
        hid.registerMatchingCallback(m) { [unowned self] device in deviceMatched(device) }
        hid.registerRemovalCallback(m) { [unowned self] device in deviceRemoved(device) }
        // No input value callback on the manager: it only delivers values of devices the manager itself
        // opened, and the devices here are opened one by one (see `deviceMatched`).
        hid.setDispatchQueue(m, queue)              // devices it finds are scheduled on the same queue
        // After stop(): the manager and this controller live until the last queued callback is done.
        hid.setCancelHandler(m) { _ = m; _ = self }
        manager = m
        hid.activate(m)
        log(.info, "headset buttons: listening for HID telephony devices")
    }

    /// Settings › Audio "Allow…": shows the system prompt when the user has not decided yet (the only place
    /// that prompts), then opens the waiting devices if access was granted.
    public func requestAccess() {
        queue.async { [self] in
            if hid.listenAccess() == .undetermined {
                log(.info, "headset buttons: asking for Input Monitoring")
                _ = hid.requestListenAccess()
            }
            openWaitingIfGranted()
        }
    }

    /// Opens the waiting devices once Input Monitoring has been granted (for example in System Settings).
    public func recheckAccess() {
        queue.async { [self] in openWaitingIfGranted() }
    }

    /// Restarts matching so the waiting devices arrive again; devices already open are skipped (queue).
    private func openWaitingIfGranted() {
        guard let old = manager, !waiting.isEmpty, hid.listenAccess() == .granted else { return }
        log(.info, "headset buttons: Input Monitoring granted, opening \(waitingOrder.compactMap { waiting[$0] }.joined(separator: ", "))")
        waiting.removeAll()
        waitingOrder.removeAll()
        publishWaiting()
        manager = nil
        hid.cancel(old)
        startMatching()
    }

    /// Switches the LEDs off, forgets the devices and stops matching. `start()` may be called again later.
    ///
    /// The callbacks are not unregistered here: IOKit traps when a callback is registered on an
    /// activated manager. Cancelling ends them; a matching callback that is already queued finds
    /// `manager == nil` and returns.
    public func stop() {
        queue.async { [self] in
            guard let m = manager else { return }
            manager = nil
            for key in order { write(HeadsetIndicators(), to: key); release(key) }
            let hadDevices = !devices.isEmpty
            devices.removeAll()
            order.removeAll()
            let hadWaiting = !waiting.isEmpty
            waiting.removeAll()
            waitingOrder.removeAll()
            hid.cancel(m)
            if hadDevices { publishDevice() }
            if hadWaiting { publishWaiting() }
            log(.info, "headset buttons: stopped")
        }
    }

    /// The call state the headset should show; written to every device whose LEDs differ.
    public func setIndicators(_ indicators: HeadsetIndicators) {
        queue.async { [self] in
            guard desired != indicators else { return }
            desired = indicators
            for key in order { write(indicators, to: key) }
        }
    }

    /// What the controller would show right now (self-test).
    public func currentIndicators() -> HeadsetIndicators {
        queue.sync { desired }
    }

    /// Waits until everything queued so far has run (tests).
    public func flush() {
        queue.sync {}
    }

    /// The off-hook the headset reported answered a call: a release within the next second is the end of a
    /// long press, not a hang-up (`HeadsetReportDecoder.noteAnswered`).
    public func callAnswered() {
        queue.async { [self] in
            let t = now()
            for key in order { devices[key]?.decoder.noteAnswered(at: t) }
        }
    }

#if DEBUG
    /// Feeds an event as if a headset had sent it (demo self-test). Takes the same path as a real report.
    public func simulate(_ event: HeadsetEvent) {
        queue.async { [self] in deliver(event) }
    }
#endif

    // MARK: - Devices (queue)

    private func deviceMatched(_ matched: HID.Device) {
        let k = hid.registryEntryID(matched)
        guard manager != nil, devices[k] == nil else { return }
        let name = hid.productName(matched)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let telephony = hid.elements(matched, page: HeadsetReportDecoder.telephonyPage)
        let inputs = telephony.filter { [.inputButton, .inputMisc].contains(hid.kind($0)) }
        guard !inputs.isEmpty else {
            log(.debug, "headset buttons: \(name ?? "HID device") has no telephony controls, ignored")
            return
        }
        let hook = inputs.first { hid.usage($0) == HeadsetReportDecoder.hookSwitch }
        let momentary = hook.map { hid.hasPreferredState($0) } ?? true
        let usages = inputs.map { "0x" + String(hid.usage($0), radix: 16) }.joined(separator: " ")
        let shown = name?.isEmpty == false ? name! : "HID telephony device"
        // A keyboard-like device is opened only with Input Monitoring: opening it otherwise prompts (#27).
        if Self.needsInputMonitoring(hid.usagePairs(matched)), hid.listenAccess() != .granted {
            if waiting[k] == nil {
                waiting[k] = shown
                waitingOrder.append(k)
                log(.info, "headset buttons: \(shown) needs Input Monitoring for its buttons, not opened (Settings › Audio)")
                publishWaiting()
            }
            return
        }
        // Our own object for the service: the manager's is already activated, and registering a
        // callback on it traps ("Device has already been activated/cancelled", SIGTRAP).
        guard let device = hid.createDevice(sameServiceAs: matched) else {
            log(.error, "headset buttons: cannot create a device for \(shown)")
            return
        }
        var leds: [UInt32: HID.Element] = [:]
        for e in hid.elements(device, page: Self.ledPage) where hid.kind(e) == .output {
            let usage = hid.usage(e)
            if [Self.ledOffHook, Self.ledRing, Self.ledMute].contains(usage), leds[usage] == nil { leds[usage] = e }
        }
        hid.setInputValueMatching(device, page: HeadsetReportDecoder.telephonyPage)
        hid.registerInputValueCallback(device) { [unowned self] value in inputValue(value) }
        hid.setDispatchQueue(device, queue)
        let status = hid.open(device)
        guard status == 0 else {
            // Never activated: dropping the object is enough.
            log(.error, "headset buttons: cannot open \(shown) (0x\(String(UInt32(bitPattern: status), radix: 16)))")
            return
        }
        // After release(): the device and this controller live until the last queued callback is done.
        hid.setCancelHandler(device) { _ = device; _ = self }
        hid.activate(device)
        devices[k] = Device(ref: device, name: shown, decoder: HeadsetReportDecoder(hookHasPreferredState: momentary), leds: leds)
        order.append(k)
        log(.info, "headset buttons: \(shown) connected, hook \(momentary ? "button" : "switch"), controls \(usages), LEDs \(leds.keys.sorted().map { "0x" + String($0, radix: 16) }.joined(separator: " "))")
        write(desired, to: k)
        publishDevice()
    }

    private func deviceRemoved(_ device: HID.Device) {
        let k = hid.registryEntryID(device)
        if waiting.removeValue(forKey: k) != nil {
            waitingOrder.removeAll { $0 == k }
            publishWaiting()
        }
        guard let d = devices[k] else { return }
        release(k)
        devices[k] = nil
        order.removeAll { $0 == k }
        log(.info, "headset buttons: \(d.name) disconnected")
        publishDevice()
    }

    /// Closes and cancels our device object (removal, stop). Values still queued find no entry in `devices`
    /// once the caller has removed it, and `inputValue` ignores them.
    private func release(_ key: UInt64) {
        guard let d = devices[key] else { return }
        hid.close(d.ref)
        hid.cancel(d.ref)
    }

    private func publishWaiting() {
        guard let permissionHandler else { return }
        let name = waitingOrder.first.flatMap { waiting[$0] }
        DispatchQueue.main.async { MainActor.assumeIsolated { permissionHandler(name) } }
    }

    private func publishDevice() {
        let name = order.first.flatMap { devices[$0]?.name }
        let deviceHandler = deviceHandler
        DispatchQueue.main.async { MainActor.assumeIsolated { deviceHandler(name) } }
    }

    // MARK: - Reports (queue)

    private func inputValue(_ value: HeadsetHIDValue) {
        let k = value.registryEntryID
        guard var d = devices[k] else { return }
        let event = d.decoder.decode(page: value.page, usage: value.usage, value: value.value, at: now())
        devices[k] = d
        log(.debug, "headset buttons: \(d.name) 0x\(String(value.page, radix: 16))/0x\(String(value.usage, radix: 16)) = \(value.value)\(event.map { " -> \($0)" } ?? "")")
        if let event { deliver(event) }
    }

    private func deliver(_ event: HeadsetEvent) {
        let handler = handler
        DispatchQueue.main.async { MainActor.assumeIsolated { handler(event) } }
    }

    private func write(_ indicators: HeadsetIndicators, to key: UInt64) {
        guard var d = devices[key], !d.leds.isEmpty, d.written != indicators else { return }
        let pairs: [(UInt32, Bool)] = [(Self.ledOffHook, indicators.offHook), (Self.ledRing, indicators.ring), (Self.ledMute, indicators.mute)]
        var failed = false
        for (usage, on) in pairs {
            guard let element = d.leds[usage] else { continue }
            if d.written.map({ Self.ledState($0, usage) == on }) == true { continue }
            if hid.setValue(d.ref, element, on ? 1 : 0) != 0 { failed = true }
        }
        if failed, !d.writeFailed {
            d.writeFailed = true
            log(.error, "headset buttons: \(d.name) refused an LED report")
        }
        d.written = indicators
        devices[key] = d
    }

    private static func ledState(_ indicators: HeadsetIndicators, _ usage: UInt32) -> Bool {
        switch usage {
        case ledOffHook: return indicators.offHook
        case ledRing: return indicators.ring
        case ledMute: return indicators.mute
        default: return false
        }
    }
}
