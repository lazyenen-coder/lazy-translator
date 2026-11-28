import SwiftUI
import Translation

@available(iOS 18.0, *)
struct TranslationControls: View {
    @ObservedObject var engine: VisualOverlayEngine
    @State private var configuration: TranslationSession.Configuration?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(engine.languagesReady ? "เตรียมภาษาอีกครั้ง" : "เตรียมภาษาจีน → ไทย") {
                if configuration != nil { configuration?.invalidate() }
                else { configuration = .init(source: Locale.Language(identifier: "zh-Hans"), target: Locale.Language(identifier: "th")) }
            }.buttonStyle(.borderedProminent).foregroundStyle(.black)
            Text(engine.translationStatus).font(.callout)
            Text("ครั้งแรกอาจต้องดาวน์โหลดโมเดลภาษาจาก Apple จากนั้นแปลบนเครื่อง")
                .font(.caption).foregroundStyle(.secondary)
        }.translationTask(configuration) { session in
            await engine.translateContinuously(using: session)
        }
    }
}
