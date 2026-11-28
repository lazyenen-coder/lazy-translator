import AVKit
import Combine
import UIKit

final class BetaSampleBufferView: UIView {
    override class var layerClass: AnyClass { AVSampleBufferDisplayLayer.self }
    var displayLayer: AVSampleBufferDisplayLayer { layer as! AVSampleBufferDisplayLayer }
}

// All layer, timer, delegate and observable state work is confined to the main queue.
final class BetaPiPController: NSObject, ObservableObject,
    AVPictureInPictureControllerDelegate, AVPictureInPictureSampleBufferPlaybackDelegate {
    @Published private(set) var possible = false
    @Published private(set) var active = false
    @Published private(set) var status = "Preparing sample video…"
    private var layer: AVSampleBufferDisplayLayer?
    private var controller: AVPictureInPictureController?
    private var observation: NSKeyValueObservation?
    private var timer: Timer?
    var displayText = "WAITING FOR OCR"
    @Published private(set) var displayAspect: CGFloat = 16 / 9
    #if VISUAL_TRANSLATION
    private var visualImage: CGImage?
    func setVisualImage(_ image: CGImage?) {
        visualImage = image
        displayAspect = image.map { CGFloat($0.width) / CGFloat($0.height) } ?? (16 / 9)
    }
    #endif
    private var tick = 0
    private var paused = false

    func attach(to view: BetaSampleBufferView) {
        guard controller == nil else { return }
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            status = "PiP is unsupported on this device."
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .moviePlayback)
            try session.setActive(true)
        } catch {
            status = "Audio session failed: \(error.localizedDescription)"
            return
        }
        let display = view.displayLayer
        display.videoGravity = .resizeAspect
        var timebase: CMTimebase?
        let result = CMTimebaseCreateWithSourceClock(allocator: kCFAllocatorDefault,
            sourceClock: CMClockGetHostTimeClock(), timebaseOut: &timebase)
        guard result == noErr, let timebase else {
            status = "Could not create video clock (\(result))."
            return
        }
        CMTimebaseSetTime(timebase, time: .zero)
        CMTimebaseSetRate(timebase, rate: 1)
        display.controlTimebase = timebase
        layer = display
        let pip = AVPictureInPictureController(contentSource: .init(
            sampleBufferDisplayLayer: display, playbackDelegate: self))
        pip.delegate = self
        pip.requiresLinearPlayback = true
        pip.canStartPictureInPictureAutomaticallyFromInline = false
        controller = pip
        observation = pip.observe(\.isPictureInPicturePossible, options: [.initial, .new]) {
            [weak self] pip, _ in
            let ready = pip.isPictureInPicturePossible
            DispatchQueue.main.async {
                guard let self else { return }
                self.possible = ready
                if !self.active { self.status = ready ? "Ready for PiP" : "Waiting for PiP eligibility…" }
            }
        }
        render()
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in self?.render() }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func render() {
        guard !paused, let layer, let timebase = layer.controlTimebase else { return }
        if layer.status == .failed { layer.flush() }
        guard layer.isReadyForMoreMediaData else { return }
        do {
            #if VISUAL_TRANSLATION
            if let visualImage {
                layer.enqueue(try VisualFrameRenderer.makeFrame(image: visualImage, at: CMTimebaseGetTime(timebase)))
                tick += 1
                return
            }
            #endif
            let frame = try BetaFrameRenderer.makeFrame(at: CMTimebaseGetTime(timebase), tick: tick, text: displayText)
            layer.enqueue(frame)
            tick += 1
        } catch {
            status = "Frame rendering failed: \(error)"
        }
    }

    func start() {
        guard possible else { status = "PiP is not eligible yet."; return }
        status = "Starting PiP…"
        controller?.startPictureInPicture()
    }
    func stop() { controller?.stopPictureInPicture() }

    func pictureInPictureControllerDidStartPictureInPicture(_ controller: AVPictureInPictureController) {
        active = true
        status = "PiP active · Go Home to test background playback"
    }
    func pictureInPictureControllerDidStopPictureInPicture(_ controller: AVPictureInPictureController) {
        active = false
        status = possible ? "Ready for PiP" : "PiP stopped"
    }
    func pictureInPictureController(_ controller: AVPictureInPictureController,
                                   failedToStartPictureInPictureWithError error: Error) {
        active = false
        status = "PiP failed: \(error.localizedDescription)"
    }
    func pictureInPictureController(_ controller: AVPictureInPictureController,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
        completionHandler(true) // The single SwiftUI screen remains mounted.
    }
    func pictureInPictureController(_ controller: AVPictureInPictureController, setPlaying playing: Bool) {
        paused = !playing
        if let timebase = layer?.controlTimebase { CMTimebaseSetRate(timebase, rate: playing ? 1 : 0) }
        controller.invalidatePlaybackState()
    }
    func pictureInPictureControllerTimeRangeForPlayback(_ controller: AVPictureInPictureController) -> CMTimeRange {
        CMTimeRange(start: .negativeInfinity, duration: .positiveInfinity)
    }
    func pictureInPictureControllerIsPlaybackPaused(_ controller: AVPictureInPictureController) -> Bool { paused }
    func pictureInPictureController(_ controller: AVPictureInPictureController,
                                   didTransitionToRenderSize newRenderSize: CMVideoDimensions) {}
    func pictureInPictureController(_ controller: AVPictureInPictureController,
                                   skipByInterval skipInterval: CMTime,
                                   completion completionHandler: @escaping () -> Void) { completionHandler() }

    deinit { timer?.invalidate() }
}
