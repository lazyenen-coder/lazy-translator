import Foundation
import Combine
#if VISUAL_TRANSLATION
import CryptoKit
#endif

final class BetaModel: ObservableObject {
    @Published private(set) var status = ""
    @Published private(set) var text = ""
    @Published private(set) var statistics = "No OCR packet received"
    @Published private(set) var prepared = false
    @Published private(set) var connection = "Not connected"
    let pip = BetaPiPController()
    #if VISUAL_TRANSLATION
    let visual = VisualOverlayEngine()
    @Published var captureRegion: CaptureRegion = .top
    @Published var captureBox: CaptureBox = {
        guard let data = UserDefaults.standard.data(forKey: "captureBox"),
              let box = try? JSONDecoder().decode(CaptureBox.self, from: data), box.isValid else { return .initial }
        return box
    }()
    func saveCaptureBox(_ box: CaptureBox) {
        guard !prepared, box.isValid else { return }
        captureBox = box; captureRegion = .custom
        if let data = try? JSONEncoder().encode(box) { UserDefaults.standard.set(data, forKey: "captureBox") }
    }
    #endif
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
        #if VISUAL_TRANSLATION
        visual.onRendered = { [weak self] image in self?.pip.setVisualImage(image) }
        #endif
        mailbox?.clearText()
    }

    func prepare() {
        guard let mailbox else {
            status = "Use Start screen OCR below. Standalone mode ends after 20 seconds with a local OCR text diagnostic."
            return
        }
        stop()
        var preparedControl = OCRControl(session: UUID(), running: true, updated: Date(), suppressCapture: foreground)
        #if VISUAL_TRANSLATION
        preparedControl.captureRegion = captureRegion
        if captureRegion == .custom {
            guard captureBox.isValid else { status = "Invalid capture box. Choose the area again."; return }
            preparedControl.captureBox = captureBox
        }
        #endif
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
        #if VISUAL_TRANSLATION
        let key = SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) }
        visual.start(session: preparedControl.session, key: key) { [weak self] port in
            guard let self, var control = self.control, control.session == preparedControl.session else { return }
            control.framePort = port
            control.frameKey = key.base64EncodedString()
            self.control = control
            do { try mailbox.send(control) }
            catch { self.status = "Image channel setup could not update control." }
        }
        #endif
        text = ""
        lastPacket = nil
        prepared = true
        preparedAt = Date()
        connection = "Waiting for broadcast extension"
        status = "HOST_CONTROL_READY: write/read-back passed. Open the broadcast panel within 120s. Extension IPC is not verified yet."
        #if VISUAL_TRANSLATION
        pip.displayText = captureRegion == .custom ? "กรอบกำหนดเอง · วาง PiP นอกกรอบ" : (captureRegion == .top ? "จับส่วนบน · วาง PiP ครึ่งล่าง" : "จับส่วนล่าง · วาง PiP ครึ่งบน")
        #endif
        tick()
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        mailbox.clearText()
    }

    private func tick() {
        #if VISUAL_TRANSLATION
        visual.expireIfNeeded()
        #endif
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
                #if VISUAL_TRANSLATION
                pip.setVisualImage(nil)
                #endif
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
            control.framePort = nil; control.frameKey = nil
            try? mailbox.send(control)
            mailbox.clearText()
        }
        timer?.invalidate()
        #if VISUAL_TRANSLATION
        visual.stop()
        #endif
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
