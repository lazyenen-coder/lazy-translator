import Foundation
import Combine

final class BetaModel: ObservableObject {
    @Published private(set) var status = ""
    @Published private(set) var text = ""
    @Published private(set) var statistics = "No OCR packet received"
    @Published private(set) var prepared = false
    @Published private(set) var connection = "Not connected"
    let pip = BetaPiPController()
    private let mailbox = OCRMailbox()
    private var control: OCRControl?
    private var timer: Timer?
    private var lastPacket: Date?
    private var foreground = true
    private var preparedAt: Date?
    var hasMailbox: Bool { mailbox != nil }
    var liveRequested: Bool { !(Bundle.main.object(forInfoDictionaryKey: "OCRAppGroupIdentifier") as? String ?? "").isEmpty }
    var groupDescription: String { mailbox?.groupIdentifier ?? "No provisioned shared container" }

    init() {
        let configured = Bundle.main.object(forInfoDictionaryKey: "OCRAppGroupIdentifier") as? String ?? ""
        if mailbox != nil { status = "App Group container accessible in HOST only; extension delivery is unverified." }
        else if !configured.isEmpty { status = "APP_GROUP_UNAVAILABLE. Configured entitlement/container failed. Do not strip entitlements." }
        else { status = "Standalone OCR diagnostic: 20 seconds. No App Group; live text delivery to PiP is unavailable." }
        connection = hasMailbox ? "Ready · host container only" : (liveRequested ? "Provisioning failed" : "Standalone OCR test · 20s")
        pip.displayText = "WAITING FOR OCR\nKeep this window in the bottom half."
        mailbox?.clearText()
    }

    func prepare() {
        guard let mailbox else {
            status = "Use Start screen OCR below. Standalone mode ends after 20 seconds with a local OCR text diagnostic."
            return
        }
        stop()
        let preparedControl = OCRControl(session: UUID(), running: true, updated: Date(), suppressCapture: foreground)
        do {
            try mailbox.send(preparedControl)
            let readBack = try mailbox.checkedControl()
            guard readBack.session == preparedControl.session, readBack.running else {
                throw NSError(domain: "OCRMailbox.HOST_READBACK_MISMATCH", code: 3)
            }
        } catch {
            status = "Host control write/read-back failed: \(mailbox.controlFailure(error))"
            connection = "Session preparation failed · see Diagnostics"
            control = nil
            return
        }
        control = preparedControl
        text = ""
        lastPacket = nil
        prepared = true
        preparedAt = Date()
        connection = "Waiting for broadcast extension"
        status = "HOST_CONTROL_READY: write/read-back passed. Open the broadcast panel within 120s. Extension IPC is not verified yet."
        tick()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        mailbox.clearText()
    }

    private func tick() {
        guard var control, let mailbox else { return }
        control.updated = Date()
        do { try mailbox.send(control); self.control = control }
        catch { status = "IPC control write failed: \(mailbox.controlFailure(error))"; connection = "Host mailbox write failed"; return }
        guard let packet = mailbox.packet(), packet.session == control.session, packet.groupIdentifier == mailbox.groupIdentifier,
              abs(packet.updated.timeIntervalSinceNow) < 4 else {
            if Date().timeIntervalSince(lastPacket ?? preparedAt ?? Date()) > 8 {
                connection = "Disconnected · no fresh extension packet"
                status = "No extension ACK/packet. Use Reset / Start session, then start Live OCR in the system panel. Host group: \(mailbox.groupIdentifier)"
                text = ""
                pip.displayText = "OCR DISCONNECTED"
            }
            return
        }
        lastPacket = packet.updated
        connection = foreground ? "Connected · OCR paused in this app" : "Connected · continuous OCR"
        status = "\(packet.state) · extension packet received"
        statistics = "Vision completed \(packet.completed)/\(packet.attempts), errors \(packet.failures) · Chinese frames \(packet.chineseFrames), retained samples \(packet.retainedSamples) · identical skipped \(packet.unchangedFrames) · Chinese changes \(packet.revisions)"
        text = packet.text
        pip.displayText = packet.text.isEmpty ? "NO TEXT IN CAPTURE AREA" : packet.text
    }

    func stop() {
        if var control, let mailbox {
            control.running = false
            control.updated = Date()
            try? mailbox.send(control)
            mailbox.clearText()
        }
        timer?.invalidate()
        timer = nil
        control = nil
        prepared = false
        preparedAt = nil
        connection = hasMailbox ? "Stop requested · check recording indicator" : (liveRequested ? "Provisioning failed" : "Standalone OCR test · use System Stop")
        text = ""
        lastPacket = nil
        pip.displayText = "OCR STOPPED"
        status = hasMailbox ? "Stop requested. Verify the system capture indicator turns off." :
            "Stop via the system broadcast panel or Control Center. No cross-process Stop channel is configured."
    }
    func setForeground(_ value: Bool) {
        foreground = value
        guard var control, let mailbox else { return }
        control.suppressCapture = value
        control.updated = Date()
        self.control = control
        try? mailbox.send(control)
    }
    func testDisplay() {
        pip.displayText = "本地显示测试\n繁體中文測試\n\nDISPLAY TEST ONLY — NOT LIVE OCR"
        status = "Synthetic Beta PiP display test only; does not verify capture or IPC."
    }
    deinit { timer?.invalidate() }
}
