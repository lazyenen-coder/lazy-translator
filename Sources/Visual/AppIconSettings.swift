import SwiftUI

struct AppIconSettings: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selected = UIApplication.shared.alternateIconName ?? "AppIcon"
    @State private var changing = false
    @State private var message = "เลือกไอคอนสำหรับหน้าจอโฮม iOS อาจแสดงข้อความยืนยันการเปลี่ยน"
    private let options: [(String, String, Color)] = [("AppIcon", "Midnight", .cyan), ("AppIconMint", "Mint", .mint), ("AppIconSunset", "Sunset", .orange)]
    var body: some View {
        NavigationStack {
            List {
                Section("ไอคอนแอป") {
                    ForEach(options, id: \.0) { option in
                        Button {
                            guard UIApplication.shared.supportsAlternateIcons else { message = "เครื่องหรือแพ็กเกจนี้ไม่รองรับไอคอนสำรอง"; return }
                            changing = true
                            UIApplication.shared.setAlternateIconName(option.0 == "AppIcon" ? nil : option.0) { error in
                                DispatchQueue.main.async {
                                    changing = false
                                    if let error { message = error.localizedDescription }
                                    else { selected = option.0; message = "เปลี่ยนไอคอนแล้ว" }
                                }
                            }
                        } label: {
                            HStack(spacing: 14) {
                                Image("Preview" + option.0).resizable().frame(width: 54, height: 54).clipShape(RoundedRectangle(cornerRadius: 13))
                                Text(option.1).foregroundStyle(.primary)
                                Spacer()
                                if selected == option.0 { Image(systemName: "checkmark.circle.fill").foregroundStyle(option.2) }
                            }.padding(.vertical, 5)
                        }.disabled(changing || selected == option.0)
                    }
                }
                Section { Text(message).font(.footnote).foregroundStyle(.secondary) }
                Section { Text("เปลี่ยนเฉพาะไอคอนของ Live ไม่กระทบแอป basic หรือ Beta และไม่เปลี่ยนสิทธิ์การเซ็นแอป") }
            }.navigationTitle("สไตล์ของคุณ").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("เสร็จ") { dismiss() } } }
        }.preferredColorScheme(.dark).tint(.mint)
    }
}
