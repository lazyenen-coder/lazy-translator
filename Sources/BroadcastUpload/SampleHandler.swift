import ReplayKit
import OSLog
import ImageIO

final class SampleHandler: RPBroadcastSampleHandler {
    private let logger = Logger(subsystem: "org.example.lazytranslator.broadcast", category: "ChineseOCR")
    private let queue = DispatchQueue(label: "LazyTranslator.OCR", qos: .utility)
    private let gate = NSLock()
    private var active = false
    private var busy = false
    private var nextFrame: UInt64 = 0
    private var engine: ChineseOCR?
    private var mailbox: OCRMailbox?
    private var session = UUID()
    private var timer: DispatchSourceTimer?
    private var started = Date()
    private var state = "Starting"

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        gate.lock()
        active = true
        nextFrame = 0
        gate.unlock()
        queue.async { [weak self] in
            guard let self else { return }
            do {
                self.engine = try ChineseOCR()
                self.mailbox = OCRMailbox()
                let configured = (Bundle.main.object(forInfoDictionaryKey: "OCRAppGroupIdentifier") as? String ?? "")
                if !configured.isEmpty, self.mailbox == nil {
                    self.end("APP_GROUP_UNAVAILABLE: entitlement/container unavailable. No fallback or entitlement removal.")
                    return
                }
                if let mailbox = self.mailbox {
                    guard let control = mailbox.control(), control.running,
                          abs(control.updated.timeIntervalSinceNow) < 8 else {
                        self.end("Open Lazy Translator Beta and tap Prepare OCR before starting broadcast.")
                        return
                    }
                    self.session = control.session
                }
                self.started = Date()
                self.state = "OCR running · top 48% only"
                self.logger.notice("OCR started; 1 fps maximum, local Vision, no image persistence.")
                let timer = DispatchSource.makeTimerSource(queue: self.queue)
                timer.schedule(deadline: .now(), repeating: 1)
                timer.setEventHandler { [weak self] in self?.heartbeat() }
                self.timer = timer
                timer.resume()
            } catch { self.end("OCR_SETUP_FAILED: \(error.localizedDescription)") }
        }
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .video, CMSampleBufferDataIsReady(sampleBuffer) else { return }
        let now = DispatchTime.now().uptimeNanoseconds
        gate.lock()
        guard active, !busy, now >= nextFrame else { gate.unlock(); return }
        busy = true
        nextFrame = now + 1_000_000_000
        gate.unlock()
        let raw = (CMGetAttachment(sampleBuffer, key: RPVideoSampleOrientationKey as CFString,
                                   attachmentModeOut: nil) as? NSNumber)?.uint32Value ?? 1
        let orientation = CGImagePropertyOrientation(rawValue: raw) ?? .up
        // One in-flight frame at most. All other frames are dropped, not queued.
        queue.async { [weak self] in
            guard let self else { return }
            defer { self.gate.lock(); self.busy = false; self.gate.unlock() }
            self.gate.lock()
            let active = self.active
            self.gate.unlock()
            guard active, let engine = self.engine,
                  let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
            if let mailbox = self.mailbox {
                guard let control = mailbox.control(), control.session == self.session,
                      control.running, !control.suppressCapture else { return }
            }
            autoreleasepool {
                do {
                    try engine.recognize(buffer, orientation: orientation)
                    self.state = "OCR running · top 48% only"
                } catch {
                    self.state = "OCR request failed: \(error.localizedDescription)"
                    self.logger.error("Vision request failed; no text or pixel data logged.")
                }
            }
        }
    }

    private func heartbeat() {
        guard let engine else { return }
        if let mailbox {
            guard let control = mailbox.control(), control.session == session,
                  control.running, abs(control.updated.timeIntervalSinceNow) < 8 else {
                end("OCR_STOPPED: stopped or host heartbeat expired.")
                return
            }
            do {
                if control.suppressCapture { state = "Beta foreground: OCR suppressed to avoid self-reading" }
                try mailbox.send(OCRPacket(session: session, updated: Date(), state: state,
                    text: engine.text, attempts: engine.attempts, unchangedFrames: engine.unchangedFrames,
                    revisions: engine.revisions, languages: engine.languages))
            } catch { end("IPC_WRITE_FAILED: shared text mailbox unavailable.") }
        } else if Date().timeIntervalSince(started) >= 20 {
            // Standalone fallback is an explicit test mode, never a claim of live IPC.
            // Text only in a local system diagnostic; never puts an image on disk.
            let excerpt = String(engine.text.prefix(500))
            end("OCR_PROBE_DONE: attempts=\(engine.attempts), skipped=\(engine.unchangedFrames), changes=\(engine.revisions), zh-Hans+zh-Hant. No IPC configured.\n\(excerpt)")
        }
    }

    private func end(_ message: String) {
        gate.lock()
        let wasActive = active
        active = false
        gate.unlock()
        guard wasActive else { return }
        timer?.cancel()
        timer = nil
        mailbox?.clearText()
        engine = nil
        logger.notice("OCR stopped; in-memory images released and latest shared text removed.")
        finishBroadcastWithError(NSError(domain: "LazyTranslator.OCR", code: 3,
            userInfo: [NSLocalizedDescriptionKey: message]))
    }
    override func broadcastPaused() { queue.async { [weak self] in self?.state = "Paused by system" } }
    override func broadcastResumed() { queue.async { [weak self] in self?.state = "OCR resumed" } }
    override func broadcastFinished() {
        gate.lock(); active = false; gate.unlock()
        queue.async { [weak self] in
            self?.timer?.cancel()
            self?.timer = nil
            self?.mailbox?.clearText()
            self?.engine = nil
        }
    }
}
