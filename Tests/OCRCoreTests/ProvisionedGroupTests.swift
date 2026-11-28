import XCTest
@testable import OCRCore

final class ProvisionedGroupTests: XCTestCase {
    let base = "group.org.lazyenen.lazytranslator.live"
    func profile(_ groups: [String]) -> [String: Any] {
        ["TeamIdentifier": ["TESTTEAM01"], "Entitlements": ["com.apple.security.application-groups": groups]]
    }
    func testDirectAndSignerSuffixedGroups() {
        XCTAssertEqual(ProvisionedGroup.resolve(requested: base, profile: profile([base])), base)
        XCTAssertEqual(ProvisionedGroup.resolve(requested: base, profile: profile([base + ".TESTTEAM01"])), base + ".TESTTEAM01")
    }
    func testRejectsUnrelatedWrongTeamAndAmbiguousGroups() {
        XCTAssertNil(ProvisionedGroup.resolve(requested: base, profile: profile(["group.someone.else"])))
        XCTAssertNil(ProvisionedGroup.resolve(requested: base, profile: profile([base + ".OTHERTEAM"])))
        XCTAssertNil(ProvisionedGroup.resolve(requested: base, profile: profile([base, base + ".TESTTEAM01"])))
        XCTAssertNil(ProvisionedGroup.resolve(requested: base, profile: [:]))
    }
    private func der(_ tag: UInt8, _ bytes: Data) -> Data {
        let length = bytes.count < 128 ? Data([UInt8(bytes.count)]) : Data([0x82, UInt8(bytes.count >> 8), UInt8(bytes.count & 255)])
        return Data([tag]) + length + bytes
    }
    func testProfileDecodeAndTruncation() throws {
        let plist = try PropertyListSerialization.data(fromPropertyList: profile([base]), format: .xml, options: 0)
        let oidSigned = der(6, Data([0x2a,0x86,0x48,0x86,0xf7,0x0d,1,7,2]))
        let oidData = der(6, Data([0x2a,0x86,0x48,0x86,0xf7,0x0d,1,7,1]))
        let content = der(0x30, oidData + der(0xa0, der(4, plist)))
        let signed = der(0x30, der(2, Data([1])) + der(0x31, Data()) + content + der(0x31, Data()))
        let cms = der(0x30, oidSigned + der(0xa0, signed))
        let decoded = try XCTUnwrap(ProvisionedGroup.decodeProfile(cms))
        XCTAssertEqual(ProvisionedGroup.resolve(requested: base, profile: decoded), base)
        XCTAssertNil(ProvisionedGroup.decodeProfile(Data(cms.dropLast())))
        XCTAssertNil(ProvisionedGroup.decodeProfile(Data([0x30,0x80])))
    }
}
