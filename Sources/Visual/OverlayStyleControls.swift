import SwiftUI

struct OverlayStyleControls: View {
    @ObservedObject var engine: VisualOverlayEngine
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("ขนาดคำแปลทับภาพ").font(.subheadline)
                Spacer()
                Text(String(format: "%.1f×", engine.overlayTextScale)).monospacedDigit().foregroundStyle(.mint)
            }
            Slider(value: $engine.overlayTextScale, in: 1...5, step: 0.1)
                .accessibilityLabel("ขยายคำแปลบนภาพ")
            Toggle("ตัวหนา · อ่านชัดขึ้น", isOn: $engine.overlayBold).font(.subheadline)
            HStack {
                Text("ความทึบพื้นหลัง").font(.subheadline)
                Spacer()
                Text("\(Int(engine.overlayOpacity * 100))%").monospacedDigit().foregroundStyle(.mint)
            }
            Slider(value: $engine.overlayOpacity, in: 0.35...1, step: 0.01)
                .accessibilityLabel("ความทึบกล่องคำแปล")
            Text("ตัวอย่างคำแปลไทย")
                .font(.system(size: 12 * engine.overlayTextScale, weight: engine.overlayBold ? .bold : .regular))
                .foregroundStyle(.white).padding(10)
                .background(Color.black.opacity(engine.overlayOpacity), in: RoundedRectangle(cornerRadius: 8))
                .frame(maxWidth: .infinity).padding(8)
                .background(Color.gray.opacity(0.3), in: RoundedRectangle(cornerRadius: 12))
                .accessibilityLabel("ตัวอย่างลักษณะคำแปล ไม่ใช่ผลแปลจริง")
            Text("ขยายเฉพาะคำแปลและกล่อง ภาพยังขนาดเดิม กล่องจะเลื่อนให้อยู่ในขอบภาพ แต่คำแปลใหญ่หลายกล่องอาจซ้อนกันหรือบังภาพได้")
                .font(.caption).foregroundStyle(.secondary)
            Button { engine.resetOverlayStyle() } label: {
                Label("คืนค่าเดิม · 1×", systemImage: "arrow.counterclockwise")
            }.font(.subheadline)
        }
    }
}
