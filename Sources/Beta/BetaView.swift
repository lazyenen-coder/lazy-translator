import SwiftUI
import ReplayKit

struct BetaView: View {
    @StateObject private var model = BetaModel()
    @Environment(\.scenePhase) private var scenePhase
    #if VISUAL_TRANSLATION
    @State private var editingCaptureBox = false
    #endif
    var body: some View {
        #if VISUAL_TRANSLATION
        LiveDashboard(model: model)
            .onChange(of: scenePhase) { model.setForeground($0 == .active) }
        #else
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String ?? "Lazy Translator Beta").font(.largeTitle.bold())
                #if VISUAL_TRANSLATION
                Text("ภาพหน้าจอพร้อมคำแปลไทย · บนเครื่อง").foregroundStyle(.secondary)
                if #available(iOS 18.0, *) { TranslationControls(engine: model.visual) }
                #else
                Text("Chinese OCR · On device · No translation").foregroundStyle(.secondary)
                #endif
                BetaVideoControls(pip: model.pip)
                #if VISUAL_TRANSLATION
                Picker("พื้นที่อ่านและแปล", selection: $model.captureRegion) {
                    Text("ส่วนบน").tag(CaptureRegion.top)
                    Text("ส่วนล่าง").tag(CaptureRegion.bottom)
                    Text("กำหนดเอง").tag(CaptureRegion.custom)
                }.pickerStyle(.segmented).disabled(model.prepared)
                if model.captureRegion == .custom {
                    Button("ปรับกรอบพื้นที่จับ…") { editingCaptureBox = true }
                        .buttonStyle(.borderedProminent).disabled(model.prepared)
                    Text("ซ้าย \(Int(model.captureBox.x * 100))% · บน \(Int(model.captureBox.y * 100))% · กว้าง \(Int(model.captureBox.width * 100))% · สูง \(Int(model.captureBox.height * 100))%")
                        .font(.caption)
                }
                Text(model.captureRegion == .custom ? "วาง PiP ทั้งกรอบไว้นอกพื้นที่ที่เลือก หยุดจับก่อนย้าย PiP หรือเปลี่ยนกรอบ"
                    : (model.captureRegion == .top
                    ? "จับส่วนบน 48% · วาง PiP ทั้งกรอบไว้ครึ่งล่าง"
                    : "จับส่วนล่าง 48% · วาง PiP ทั้งกรอบไว้ครึ่งบน"))
                    .font(.callout.bold()).foregroundStyle(.orange)
                Text("เปลี่ยนพื้นที่: หยุด OCR และ PiP → รอสัญลักษณ์แชร์หน้าจอดับ → เลือกพื้นที่ → เริ่ม session และ PiP → ย้าย PiP ไปครึ่งตรงข้าม → เริ่ม Broadcast อีกครั้ง")
                    .font(.caption).foregroundStyle(.secondary)
                #else
                Text("Capture area: TOP 48% only. Keep PiP entirely in the BOTTOM HALF, including after resizing. Stop capture before moving it.")
                    .font(.callout.bold()).foregroundStyle(.orange)
                #endif
                Text(model.connection).font(.headline)
                if model.hasMailbox {
                    Button(model.prepared ? "Reset / Start session" : "Start OCR session") { model.prepare() }.buttonStyle(.borderedProminent)
                }
                if !model.liveRequested || model.hasMailbox { HStack {
                    BetaBroadcastPicker().frame(width: 52, height: 52)
                    Text("Start screen OCR / System Stop\nTap the system button, then Start Broadcast or Stop Broadcast.")
                } }
                Button("Stop OCR and PiP") { model.stop(); model.pip.stop() }.buttonStyle(.bordered)
                if !model.text.isEmpty { Text(model.text).textSelection(.enabled) }
                DisclosureGroup("Diagnostics") {
                    Text(model.status).textSelection(.enabled)
                    Text(model.groupDescription).font(.caption).textSelection(.enabled)
                    Text(model.statistics).font(.caption.monospaced())
                    Button("Test display only (synthetic)") { model.testDisplay() }
                }
                if !model.liveRequested {
                Text("No App Group build: a 20-second OCR test retains the best Chinese samples in RAM. Numbers cannot replace them. The system diagnostic may appear after switching apps; its timing is controlled by iOS. No live OCR delivery to PiP in this mode.")
                    .font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("Live mode needs matching App Group provisioning in BOTH processes. No 20-second limit when connected.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }.padding(20)
        }.background(Color.black)
            .onChange(of: scenePhase) { model.setForeground($0 == .active) }
            #if VISUAL_TRANSLATION
            .fullScreenCover(isPresented: $editingCaptureBox) {
                CaptureBoxEditor(draft: model.captureBox) { model.saveCaptureBox($0) }
            }
            #endif
        #endif
    }
}

struct BetaVideoControls: View {
    @ObservedObject var pip: BetaPiPController
    var body: some View {
        VStack(alignment: .leading) {
            BetaVideoSurface(pip: pip).aspectRatio(pip.displayAspect, contentMode: .fit)
            Text(pip.status).font(.caption)
            HStack {
                Button("Start PiP") { pip.start() }.disabled(!pip.possible || pip.active)
                Button("Stop PiP") { pip.stop() }.disabled(!pip.active)
            }.buttonStyle(.borderedProminent)
        }
    }
}
struct BetaVideoSurface: UIViewRepresentable {
    let pip: BetaPiPController
    func makeUIView(context: Context) -> BetaSampleBufferView {
        let view = BetaSampleBufferView()
        pip.attach(to: view)
        return view
    }
    func updateUIView(_ uiView: BetaSampleBufferView, context: Context) {}
}
struct BetaBroadcastPicker: UIViewRepresentable {
    func makeUIView(context: Context) -> RPSystemBroadcastPickerView {
        let view = RPSystemBroadcastPickerView(frame: CGRect(x: 0, y: 0, width: 52, height: 52))
        view.tintColor = .white
        view.backgroundColor = .darkGray
        view.layer.cornerRadius = 12
        view.accessibilityLabel = "Open system screen broadcast controls"
        // Discover the embedded extension ID instead of assuming the signer preserves a suffix.
        if let plugins = Bundle.main.builtInPlugInsURL,
           let items = try? FileManager.default.contentsOfDirectory(at: plugins, includingPropertiesForKeys: nil),
           let bundle = items.filter({ $0.pathExtension == "appex" }).compactMap({ Bundle(url: $0) }).first {
            view.preferredExtension = bundle.bundleIdentifier
        }
        view.showsMicrophoneButton = false
        return view
    }
    func updateUIView(_ uiView: RPSystemBroadcastPickerView, context: Context) {}
}
