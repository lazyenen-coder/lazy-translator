import Foundation

public enum ProvisionedGroup {
    // A profile is configuration evidence, not an authority to grant access.
    // iOS must separately allow containerURL and actual cross-process reads/writes.
    public static func resolve(requested: String, profile: [String: Any]) -> String? {
        guard requested.hasPrefix("group."),
              let entitlements = profile["Entitlements"] as? [String: Any],
              let groups = entitlements["com.apple.security.application-groups"] as? [String],
              let teams = profile["TeamIdentifier"] as? [String] else { return nil }
        let allowed = groups.filter { candidate in
            candidate == requested || teams.contains { candidate == requested + "." + $0 }
        }
        let unique = Set(allowed)
        return unique.count == 1 ? unique.first : nil
    }

    public static func decodeProfile(_ data: Data) -> [String: Any]? {
        guard data.count <= 2_000_000 else { return nil }
        func value(_ data: Data, _ offset: inout Int) -> (UInt8, Data)? {
            let bytes = [UInt8](data)
            guard offset + 2 <= bytes.count else { return nil }
            let tag = bytes[offset]
            var length = Int(bytes[offset + 1])
            offset += 2
            if length & 128 != 0 {
                let count = length & 127
                guard count > 0, count <= 4, offset + count <= bytes.count else { return nil }
                length = 0
                for byte in bytes[offset..<(offset + count)] { length = length * 256 + Int(byte) }
                offset += count
            }
            guard length <= bytes.count - offset else { return nil }
            let result = Data(bytes[offset..<(offset + length)])
            offset += length
            return (tag, result)
        }
        func children(_ data: Data) -> [(UInt8, Data)]? {
            var cursor = 0
            var output: [(UInt8, Data)] = []
            while cursor < data.count {
                guard output.count < 128, let item = value(data, &cursor) else { return nil }
                output.append(item)
            }
            return output
        }
        var cursor = 0
        guard let root = value(data, &cursor), root.0 == 0x30, cursor == data.count,
              let outer = children(root.1), outer.count == 2,
              outer[0].0 == 6, outer[0].1 == Data([0x2a,0x86,0x48,0x86,0xf7,0x0d,1,7,2]),
              outer[1].0 == 0xa0 else { return nil }
        cursor = 0
        guard let signed = value(outer[1].1, &cursor), signed.0 == 0x30,
              let fields = children(signed.1), fields.count >= 4, fields[2].0 == 0x30,
              let content = children(fields[2].1), content.count == 2, content[1].0 == 0xa0 else { return nil }
        cursor = 0
        guard let wrapped = value(content[1].1, &cursor) else { return nil }
        let payload: Data
        if wrapped.0 == 4 { payload = wrapped.1 }
        else if wrapped.0 == 0x24, let parts = children(wrapped.1), parts.allSatisfy({ $0.0 == 4 }) {
            payload = parts.reduce(into: Data()) { $0.append($1.1) }
        } else { return nil }
        return (try? PropertyListSerialization.propertyList(from: payload, options: [], format: nil)) as? [String: Any]
    }
}
