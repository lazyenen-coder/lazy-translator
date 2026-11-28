import ReplayKit
import OSLog

final class SampleHandler: RPBroadcastSampleHandler {
    private let logger = Logger(subsystem: "org.example.lazytranslator.broadcast", category: "FrameProbe")
    private let lock = NSLock()
    private var frameCount = 0
    private var ended = false

    override func broadcastStarted(withSetupInfo setupInfo: [String: NSObject]?) {
        lock.lock()
        frameCount = 0
        ended = false
        lock.unlock()
        logger.notice("Frame probe started. No pixel data is logged, persisted or transmitted.")
    }

    override func processSampleBuffer(_ sampleBuffer: CMSampleBuffer, with sampleBufferType: RPSampleBufferType) {
        guard sampleBufferType == .video, CMSampleBufferDataIsReady(sampleBuffer),
              CMSampleBufferGetImageBuffer(sampleBuffer) != nil else { return }
        lock.lock()
        guard !ended else { lock.unlock(); return }
        frameCount += 1
        let shouldFinish = frameCount >= 30
        if shouldFinish { ended = true }
        lock.unlock()
        // Only inspect validity; never retain the buffer or access its pixels.
        if shouldFinish {
            logger.notice("FRAME_PROBE_PASS: 30 valid video frames received.")
            finishBroadcastWithError(NSError(domain: "LazyTranslator.FrameProbe", code: 30,
                userInfo: [NSLocalizedDescriptionKey:
                    "FRAME_PROBE_PASS: received 30 valid screen video frames. Probe stopped intentionally; no images saved or uploaded."]))
        }
    }

    override func broadcastPaused() { logger.notice("Frame probe paused.") }
    override func broadcastResumed() { logger.notice("Frame probe resumed.") }
    override func broadcastFinished() {
        lock.lock()
        ended = true
        let count = frameCount
        lock.unlock()
        logger.notice("Frame probe finished; valid video frame count: \(count, privacy: .public)")
    }
}
