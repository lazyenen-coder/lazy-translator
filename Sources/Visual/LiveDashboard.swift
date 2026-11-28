import SwiftUI

struct LivePanel<Content: View>: View {
    let title: String
    let symbol: String
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Label(title, systemImage: symbol).font(.headline).foregroundStyle(.white)
            content
        }.frame(maxWidth: .infinity, alignment: .leading).padding(18)
            .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.08)))
    }
}

struct LiveDashboard: View {
    @ObservedObject var model: BetaModel
    @State private var editing = false
    @State private var appearance = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                LivePanel(title: "หน้าต่างแปลของคุณ", symbol: "pip") {
                    LivePreview(pip: model.pip, engine: model.visual)
                    DisplayControls(engine: model.visual)
                }
                LivePanel(title: "1 · เตรียมภาษา", symbol: "character.bubble") {
                    TranslationControls(engine: model.visual)
                }
                LivePanel(title: "2 · เลือกพื้นที่อ่าน", symbol: "viewfinder") {
                    Picker("พื้นที่จับ", selection: $model.captureRegion) {
                        Text("ส่วนบน").tag(CaptureRegion.top)
                        Text("ส่วนล่าง").tag(CaptureRegion.bottom)
                        Text("กำหนดเอง").tag(CaptureRegion.custom)
                    }.pickerStyle(.segmented).disabled(model.prepared)
                    if model.captureRegion == .custom {
                        Button { editing = true } label: {
                            Label("ปรับกรอบ / นำเข้าภาพอ้างอิง", systemImage: "crop").frame(maxWidth: .infinity)
                        }.buttonStyle(.bordered).disabled(model.prepared)
                        Text("ซ้าย \(Int(model.captureBox.x * 100))% · บน \(Int(model.captureBox.y * 100))% · กว้าง \(Int(model.captureBox.width * 100))% · สูง \(Int(model.captureBox.height * 100))%")
                            .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    Label(placement, systemImage: "rectangle.inset.filled.and.person.filled")
                        .font(.callout).foregroundStyle(Color.orange.opacity(0.95))
                    Text("ดูวิดีโอ: เลือกกรอบเฉพาะแถบซับ แล้วใช้โหมดซับไทยตัวใหญ่ วิดีโอต้นฉบับจะเล่นขนาดเดิม")
                        .font(.caption).foregroundStyle(.secondary)
                    if model.prepared {
                        Text("หยุด OCR และรอไฟแชร์หน้าจอดับ ก่อนเปลี่ยนกรอบหรือย้าย PiP")
                            .font(.caption).foregroundStyle(.orange)
                    }
                }
                LivePanel(title: "3 · เริ่มแปลบนหน้าจอ", symbol: "play.circle") {
                    Label(model.connection, systemImage: model.prepared ? "dot.radiowaves.left.and.right" : "circle.dotted")
                        .font(.subheadline).foregroundStyle(.secondary)
                    if model.hasMailbox {
                        Button { model.prepare() } label: {
                            Label(model.prepared ? "เริ่ม session ใหม่" : "เตรียม OCR session", systemImage: "bolt.fill")
                                .frame(maxWidth: .infinity).padding(.vertical, 6)
                        }.buttonStyle(.borderedProminent).foregroundStyle(.black)
                    } else {
                        Text("App Group ใช้ไม่ได้บนเครื่องนี้ ตรวจการติดตั้งผ่าน AltStore และดูรายละเอียดด้านล่าง")
                            .foregroundStyle(.orange)
                    }
                    HStack(spacing: 14) {
                        BetaBroadcastPicker().frame(width: 52, height: 52)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("เริ่ม / หยุดแชร์หน้าจอ").font(.subheadline.bold())
                            Text("เตรียม session → เปิด PiP → วางนอกกรอบ → กดปุ่มระบบและ Start Broadcast")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Button(role: .destructive) { model.stop(); model.pip.stop() } label: {
                        Label("หยุด OCR และ PiP", systemImage: "stop.fill").frame(maxWidth: .infinity)
                    }.buttonStyle(.bordered)
                }
                DisclosureGroup {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(model.status)
                        Text(model.visual.status)
                        Text(model.statistics)
                        Text(model.groupDescription)
                    }.font(.caption).textSelection(.enabled).padding(.top, 10)
                } label: { Label("รายละเอียดการเชื่อมต่อ", systemImage: "waveform.path.ecg").font(.subheadline) }
                Text("ประมวลผลบน iPhone · ไม่บันทึกหรืออัปโหลดภาพหน้าจอ")
                    .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity).padding(.bottom, 12)
            }.padding(20).frame(maxWidth: 650)
                .frame(maxWidth: .infinity)
        }.background {
            LinearGradient(colors: [Color(red: 0.035, green: 0.08, blue: 0.14), Color(red: 0.025, green: 0.035, blue: 0.065)], startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea()
        }.tint(.mint)
            .fullScreenCover(isPresented: $editing) { CaptureBoxEditor(draft: model.captureBox) { model.saveCaptureBox($0) } }
            .sheet(isPresented: $appearance) { AppIconSettings() }
    }
    private var placement: String {
        switch model.captureRegion {
        case .top: return "จับส่วนบน 48% · วาง PiP ทั้งกรอบไว้ครึ่งล่าง"
        case .bottom: return "จับส่วนล่าง 48% · วาง PiP ทั้งกรอบไว้ครึ่งบน"
        case .custom: return "วาง PiP ทั้งกรอบไว้นอกพื้นที่ที่เลือก เพื่อไม่ให้จับภาพตัวเอง"
        }
    }
    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text("LAZY TRANSLATOR").font(.caption.bold()).tracking(2.5).foregroundStyle(.mint)
                Text("อ่านโลกในแบบคุณ").font(.system(size: 30, weight: .bold, design: .rounded))
                Text("จีน → ไทย  ·  LIVE 0.6.1").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button { appearance = true } label: {
                Image(systemName: "paintpalette").font(.title3).frame(width: 44, height: 44)
                    .background(.white.opacity(0.07), in: Circle())
            }.accessibilityLabel("เปลี่ยนไอคอนแอป")
        }.padding(.vertical, 10)
    }
}

struct LivePreview: View {
    @ObservedObject var pip: BetaPiPController
    @ObservedObject var engine: VisualOverlayEngine
    var body: some View {
        VStack(spacing: 12) {
            BetaVideoSurface(pip: pip).aspectRatio(pip.displayAspect, contentMode: .fit)
                .frame(maxHeight: 300).background(.black)
                .overlay {
                    if engine.receivedFrames == 0 {
                        VStack(spacing: 8) {
                            Image(systemName: engine.displayMode == .subtitles ? "captions.bubble" : "viewfinder").font(.title2).foregroundStyle(.mint)
                            Text(engine.displayMode == .subtitles ? "ตัวอย่างขนาดซับไทย" : "ภาพแปลจะแสดงตรงนี้")
                                .font(.system(size: engine.displayMode == .subtitles ? CGFloat(engine.subtitleFontSize / 3) : 18, weight: .semibold))
                            Text("เริ่มแชร์หน้าจอเพื่อรับคำแปลจริง").font(.caption).foregroundStyle(.secondary)
                        }.padding().multilineTextAlignment(.center).allowsHitTesting(false)
                    }
                }.clipShape(RoundedRectangle(cornerRadius: 14))
            HStack {
                Button { pip.start() } label: { Label("เปิด PiP", systemImage: "pip.enter") }
                    .disabled(!pip.possible || pip.active)
                Spacer()
                Button { pip.stop() } label: { Label("ปิด PiP", systemImage: "pip.exit") }.disabled(!pip.active)
            }.buttonStyle(.bordered)
        }
    }
}

struct DisplayControls: View {
    @ObservedObject var engine: VisualOverlayEngine
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("รูปแบบ PiP", selection: $engine.displayMode) {
                Text("ภาพพร้อมคำแปล").tag(PiPDisplayMode.overlay)
                Text("ซับไทยตัวใหญ่").tag(PiPDisplayMode.subtitles)
            }.pickerStyle(.segmented)
            if engine.displayMode == .subtitles {
                HStack {
                    Text("ขนาดตัวอักษร").font(.subheadline)
                    Spacer()
                    Text("\(Int(engine.subtitleFontSize))").monospacedDigit().foregroundStyle(.mint)
                }
                HStack {
                    Image(systemName: "textformat.size.smaller")
                    Slider(value: $engine.subtitleFontSize, in: 40...100, step: 2).accessibilityLabel("ขนาดซับไทย")
                    Image(systemName: "textformat.size.larger")
                }
                Text("ข้อความยาวแบ่งหน้าอัตโนมัติทุก 4 วินาที · กลับหน้าแอปเพื่อปรับขนาดหรือสลับโหมด")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                Text("ภาพจากกรอบที่เลือก พร้อมคำแปลทับตำแหน่งเดิม")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
