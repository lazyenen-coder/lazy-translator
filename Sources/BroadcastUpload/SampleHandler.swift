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
    #if VISUAL_TRANSLATION
    private let visualSender = LoopbackFrameSender()
    private var visualSequence = 0
    #endif
    private var mailbox: OCRMailbox?
    private var session = UUID()
    private var timer: DispatchSourceTimer?
    private var started = DispatchTime.now().uptimeNanoseconds
    private var state = "Starting"
    private var connectedAt = DispatchTime.now().uptimeNanoseconds

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        started = DispatchTime.now().uptimeNanoseconds
        gate.lock()
        active = true
        nextFrame = 0
        gate.unlock()
        queue.async { [weak self] in
            guard let self else { return }
            do {
                self.mailbox = OCRMailbox()
                let configured = (Bundle.main.object(forInfoDictionaryKey: "OCRAppGroupIdentifier") as? String ?? "")
                if !configured.isEmpty, self.mailbox == nil {
                    self.end("APP_GROUP_UNAVAILABLE: entitlement/container unavailable. No fallback or entitlement removal.")
                    return
                }
                if let mailbox = self.mailbox {
                    let control: OCRControl
                    do { control = try mailbox.checkedControl() }
                    catch {
                        self.end("\(mailbox.controlFailure(error)); group=\(mailbox.groupIdentifier). Open Lazy Translator Live, tap Reset / Start session, then start Live OCR broadcast.")
                        return
                    }
                    if let reason = OCRSessionPolicy.rejection(running: control.running, updated: control.updated,
                                                               now: Date(), starting: true) {
                        self.end("\(reason); age=\(Int(Date().timeIntervalSince(control.updated)))s; group=\(mailbox.groupIdentifier). Open Lazy Translator Live and tap Reset / Start session before broadcasting.")
                        return
                    }
                    self.session = control.session
                    self.connectedAt = DispatchTime.now().uptimeNanoseconds
                }
                self.engine = try ChineseOCR()
                #if VISUAL_TRANSLATION
                let regionControl = self.mailbox?.control()
                self.engine?.captureRegion = regionControl?.captureRegion ?? .top
                if self.engine?.captureRegion == .custom {
                    guard let box = regionControl?.captureBox, box.isValid else {
                        self.end("INVALID_CAPTURE_BOX: Open Live and choose the capture area again.")
                        return
                    }
                    self.engine?.captureBox = box
                }
                #endif
                self.state = "OCR running · \(self.engine?.captureRegion.rawValue ?? "top") capture area"
                self.logger.notice("OCR started; 1 fps maximum, local Vision, no image persistence.")
                let timer = DispatchSource.makeTimerSource(queue: self.queue)
                timer.schedule(deadline: .now(), repeating: 1)
                timer.setEventHandler { [weak self] in self?.heartbeat() }
                self.timer = timer
                timer.resume()
                self.heartbeat() // Send the first extension ACK without waiting for a screen frame.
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
                      control.running, !control.suppressCapture,
                      abs(control.updated.timeIntervalSinceNow) <= OCRSessionPolicy.heartbeatTimeout else { return }
            }
            autoreleasepool {
                do {
                    try engine.recognize(buffer, orientation: orientation)
                    self.state = engine.frameStatus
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
            let control: OCRControl
            do { control = try mailbox.checkedControl() }
            catch {
                end("\(mailbox.controlFailure(error)); group=\(mailbox.groupIdentifier)")
                return
            }
            guard control.session == session else {
                end("SESSION_REPLACED: start the system broadcast again after resetting the Live session.")
                return
            }
            let connectedFor = Double(DispatchTime.now().uptimeNanoseconds - connectedAt) / 1_000_000_000
            if let reason = OCRSessionPolicy.rejection(running: control.running, updated: control.updated,
                                                       now: Date(), starting: false, connectedFor: connectedFor) {
                end("\(reason); age=\(Int(Date().timeIntervalSince(control.updated)))s; group=\(mailbox.groupIdentifier)")
                return
            }
            #if VISUAL_TRANSLATION
            if !control.suppressCapture, abs(control.updated.timeIntervalSinceNow) <= OCRSessionPolicy.heartbeatTimeout,
               let port = control.framePort, let encodedKey = control.frameKey,
               let key = Data(base64Encoded: encodedKey), key.count == 32,
               let jpeg = engine.visualJPEG, Date().timeIntervalSince(engine.visualCaptured) < 4 {
                visualSequence += 1
                visualSender.offer(VisualPacket(session: session, sequence: visualSequence,
                    captured: engine.visualCaptured, jpeg: jpeg, blocks: engine.visualBlocks), port: port, key: key)
            }
            #endif
            do {
                if control.suppressCapture { state = "EXTENSION_ACK: Live foreground; OCR paused to avoid self-reading" }
                try mailbox.send(OCRPacket(session: session, updated: Date(), groupIdentifier: mailbox.groupIdentifier, state: state,
                    text: engine.text, attempts: engine.attempts,
                    completed: engine.completed, failures: engine.failures,
                    chineseFrames: engine.samples.qualifyingFrames, retainedSamples: engine.samples.samples.count,
                    unchangedFrames: engine.unchangedFrames, revisions: engine.revisions, languages: engine.languages))
            } catch { end("IPC_WRITE_FAILED: shared text mailbox unavailable.") }
        } else if Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000_000 >= 20 {
            let elapsed = Double(DispatchTime.now().uptimeNanoseconds - started) / 1_000_000_000
            // Final report uses bounded, ranked Chinese history in RAM, never the last raw frame.
            let completed = engine.completed
            let chinese = engine.samples.samples.count
            self.logger.notice("OCR_FINISH_REQUESTED elapsed=\(elapsed, privacy: .public) completed=\(completed, privacy: .public) keptChinese=\(chinese, privacy: .public). System UI timing is not controlled by this extension.")
            end(engine.diagnostic(elapsed: elapsed))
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
        #if VISUAL_TRANSLATION
        visualSender.stop()
        #endif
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
            #if VISUAL_TRANSLATION
            self?.visualSender.stop()
            #endif
        }
    }
}
