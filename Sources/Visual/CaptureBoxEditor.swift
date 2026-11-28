import SwiftUI
import PhotosUI

struct CaptureBoxEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var draft: CaptureBox
    let save: (CaptureBox) -> Void
    @State private var gestureStart: CaptureBox?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var reference: UIImage?
    @State private var loading = false
    @State private var importToken = UUID()
    @Environment(\.scenePhase) private var scenePhase
    @State private var importMessage = "นำเข้าภาพหน้าจอเต็มจอจากแอปที่ต้องการ แล้วลากกรอบทับตำแหน่งจริง"
    @State private var screenSize = UIScreen.main.bounds.size

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text("ลากในกรอบเพื่อย้าย · ลากจุดมุมขวาล่างเพื่อปรับขนาด")
                    .font(.callout).multilineTextAlignment(.center)
                HStack {
                    PhotosPicker(selection: $selectedPhoto, matching: .images, preferredItemEncoding: .current) {
                        Label(reference == nil ? "นำเข้าภาพหน้าจอ" : "เปลี่ยนภาพอ้างอิง", systemImage: "photo.on.rectangle")
                    }.buttonStyle(.borderedProminent).foregroundStyle(.black).disabled(loading)
                    if reference != nil {
                        Button("เอารูปออก") { importToken = UUID(); loading = false; reference = nil; selectedPhoto = nil; importMessage = "ใช้แบบจำลองเต็มจอ · ไม่เก็บภาพอ้างอิง" }
                    }
                    if loading { ProgressView() }
                }
                Text(importMessage).font(.caption).foregroundStyle(.secondary)
                GeometryReader { geometry in
                    let fit = ReferenceGeometry.aspectFit(screen: screenSize, canvas: geometry.size)
                    let size = fit.size
                    ZStack(alignment: .topLeading) {
                        Color(white: 0.12)
                        if let reference {
                            Image(uiImage: reference).resizable().frame(width: size.width, height: size.height)
                        } else {
                            VStack { Text("ขอบบนจอ"); Spacer(); Text("ขอบล่างจอ") }
                                .font(.caption).foregroundStyle(.secondary).padding(8)
                                .frame(width: size.width, height: size.height)
                        }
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
                    }.frame(width: size.width, height: size.height).clipped()
                        .position(x: fit.midX, y: fit.midY)
                }.frame(maxWidth: .infinity, maxHeight: .infinity)
                    .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
                        let updated = UIScreen.main.bounds.size
                        if updated != screenSize {
                            screenSize = updated
                            reference = nil; selectedPhoto = nil; gestureStart = nil
                            importMessage = "แนวจอเปลี่ยนแล้ว นำเข้าภาพที่ตรงกับแนวจอใหม่อีกครั้ง"
                        }
                    }
                Text("ซ้าย \(Int(draft.x * 100))% · บน \(Int(draft.y * 100))% · กว้าง \(Int(draft.width * 100))% · สูง \(Int(draft.height * 100))%")
                    .font(.caption.monospacedDigit())
                Text("เว้นที่วาง PiP ทั้งกรอบนอกพื้นที่สีฟ้า ถ้า PiP ทับกรอบจะจับภาพตัวเองซ้ำ ใช้แนวตั้ง/แนวนอนเดียวกับตอนเลือก")
                    .font(.callout).foregroundStyle(.orange)
                HStack {
                    Button("คืนกรอบเริ่มต้น") { draft = .initial }
                    Spacer()
                    Text("รูปใช้ชั่วคราว · จำเฉพาะพิกัด").font(.caption).foregroundStyle(.secondary)
                }
            }.padding()
                .navigationTitle("กำหนดพื้นที่จับ").navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("ยกเลิก") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("ใช้กรอบนี้") { if draft.isValid { save(draft); dismiss() } }.disabled(!draft.isValid || loading)
                    }
                }
        }.preferredColorScheme(.dark).tint(.mint)
            .task(id: selectedPhoto) {
                guard let item = selectedPhoto else { return }
                let token = UUID(); importToken = token
                loading = true; reference = nil
                importMessage = "กำลังอ่านภาพอ้างอิง…"
                defer { if importToken == token { loading = false } }
                do {
                    guard let data = try await item.loadTransferable(type: Data.self) else { throw ReferenceImage.Failure.invalid }
                    try Task.checkCancellation()
                    let size = screenSize
                    let decoded = try await Task.detached(priority: .userInitiated) { try ReferenceImage.decode(data, screen: size) }.value
                    try Task.checkCancellation()
                    guard importToken == token else { return }
                    reference = decoded
                    importMessage = "ลากกรอบทับภาพได้เลย · ใช้ภาพเต็มจอ ไม่ครอป · แอปไม่บันทึกหรืออัปโหลดรูป"
                } catch is CancellationError { }
                catch { if !Task.isCancelled { importMessage = error.localizedDescription } }
            }
            .onChange(of: scenePhase) { phase in
                if phase == .background { importToken = UUID(); reference = nil; selectedPhoto = nil; loading = false }
            }
            .onDisappear { importToken = UUID(); reference = nil; selectedPhoto = nil; loading = false }
    }
}
