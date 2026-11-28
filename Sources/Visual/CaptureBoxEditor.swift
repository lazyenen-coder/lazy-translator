import SwiftUI

struct CaptureBoxEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var draft: CaptureBox
    let save: (CaptureBox) -> Void
    @State private var gestureStart: CaptureBox?

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text("ลากในกรอบเพื่อย้าย · ลากจุดมุมขวาล่างเพื่อปรับขนาด")
                    .font(.callout).multilineTextAlignment(.center)
                Text("แบบจำลองเต็มจอ ไม่ใช่ภาพ Douban · ตำแหน่งนับจากขอบจอ รวมแถบสถานะ")
                    .font(.caption).foregroundStyle(.secondary)
                GeometryReader { geometry in
                    let size = geometry.size
                    ZStack(alignment: .topLeading) {
                        Color(white: 0.12)
                        VStack { Text("ขอบบนจอ"); Spacer(); Text("ขอบล่างจอ") }
                            .font(.caption).foregroundStyle(.secondary).padding(8)
                            .frame(width: size.width, height: size.height)
                        Rectangle().fill(.cyan.opacity(0.18))
                            .overlay(Rectangle().stroke(.cyan, lineWidth: 2))
                            .overlay(Text("พื้นที่จับและแปล").font(.caption).foregroundStyle(.white))
                            .frame(width: size.width * draft.width, height: size.height * draft.height)
                            .offset(x: size.width * draft.x, y: size.height * draft.y)
                            .gesture(DragGesture().onChanged { value in
                                if gestureStart == nil { gestureStart = draft }
                                if let start = gestureStart {
                                    draft = start.moved(dx: value.translation.width / size.width, dy: value.translation.height / size.height)
                                }
                            }.onEnded { _ in gestureStart = nil })
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .foregroundStyle(.black).frame(width: 44, height: 44).background(.cyan, in: Circle())
                            .position(x: size.width * (draft.x + draft.width) - 12,
                                      y: size.height * (draft.y + draft.height) - 12)
                            .accessibilityLabel("ปรับขนาดกรอบ")
                            .gesture(DragGesture().onChanged { value in
                                if gestureStart == nil { gestureStart = draft }
                                if let start = gestureStart {
                                    draft = start.resized(dw: value.translation.width / size.width, dh: value.translation.height / size.height)
                                }
                            }.onEnded { _ in gestureStart = nil })
                    }.clipped()
                }
                .aspectRatio(UIScreen.main.bounds.width / UIScreen.main.bounds.height, contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                Text("ซ้าย \(Int(draft.x * 100))% · บน \(Int(draft.y * 100))% · กว้าง \(Int(draft.width * 100))% · สูง \(Int(draft.height * 100))%")
                    .font(.caption.monospacedDigit())
                Text("เว้นที่วาง PiP ทั้งกรอบนอกพื้นที่สีฟ้า ถ้า PiP ทับกรอบจะจับภาพตัวเองซ้ำ ใช้แนวตั้ง/แนวนอนเดียวกับตอนเลือก")
                    .font(.callout).foregroundStyle(.orange)
                Button("คืนกรอบเริ่มต้น") { draft = .initial }
            }.padding()
                .navigationTitle("กำหนดพื้นที่จับ").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("ยกเลิก") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("ใช้กรอบนี้") { if draft.isValid { save(draft); dismiss() } }.disabled(!draft.isValid)
                    }
                }
        }.preferredColorScheme(.dark)
    }
}
