import SwiftUI
import Translation

@available(iOS 18.0, *)
struct TranslationControls: View {
    @ObservedObject var engine: VisualOverlayEngine
    @State private var configuration: TranslationSession.Configuration?
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(engine.languagesReady ? "Re-prepare Chinese → Thai" : "1. Prepare Chinese → Thai") {
                if configuration != nil { configuration?.invalidate() }
                else { configuration = .init(source: Locale.Language(identifier: "zh-Hans"), target: Locale.Language(identifier: "th")) }
            }.buttonStyle(.borderedProminent)
            Text(engine.status).font(.callout)
            Text(engine.translationStatus).font(.callout)
            Text("First use may download Apple's language models. Choose top or bottom capture below; keep PiP in the opposite half. Images stay on this iPhone.")
                .font(.caption).foregroundStyle(.secondary)
        }.translationTask(configuration) { session in
            await engine.translateContinuously(using: session)
        }
    }
}
