import SwiftUI
import AVKit
#if EXPERIMENTAL_BROADCAST
import ReplayKit
#endif

struct ContentView: View {
    @StateObject private var pip = PiPController()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Lazy Translator").font(.largeTitle.bold())
                Text("Phase 1 · Fixed text video · No OCR or translation")
                    .foregroundStyle(.secondary)
                VideoSurface(controller: pip)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                Text(pip.status).accessibilityIdentifier("pipStatus")
                HStack {
                    Button("Start PiP") { pip.start() }
                        .disabled(!pip.possible || pip.active)
                    Button("Stop") { pip.stop() }.disabled(!pip.active)
                }.buttonStyle(.borderedProminent)
                Text("Wait for Ready, then start PiP and go Home. Text is rendered into video frames on this device.")
                    .font(.callout).foregroundStyle(.secondary)
                #if EXPERIMENTAL_BROADCAST
                Divider()
                Text("Experimental screen-frame probe").font(.headline)
                Text("Tap the system broadcast button, select Lazy Translator Frame Probe, and start. After 30 valid video frames the probe stops with a diagnostic message. No images are saved or sent.")
                    .font(.callout)
                BroadcastPicker().frame(width: 56, height: 56)
                Text("No communication with PiP or the host app is implemented.")
                    .font(.caption).foregroundStyle(.secondary)
                #endif
            }.padding(24)
        }.background(Color.black)
    }
}

struct VideoSurface: UIViewRepresentable {
    let controller: PiPController
    func makeUIView(context: Context) -> SampleBufferView {
        let view = SampleBufferView()
        controller.attach(to: view)
        return view
    }
    func updateUIView(_ uiView: SampleBufferView, context: Context) {}
}

#if EXPERIMENTAL_BROADCAST
struct BroadcastPicker: UIViewRepresentable {
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let picker = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 56, height: 56))
        picker.preferredExtension = (Bundle.main.bundleIdentifier ?? "") + ".broadcast"
        picker.showsMicrophoneButton = false
        return picker
    }
    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {}
}
#endif
