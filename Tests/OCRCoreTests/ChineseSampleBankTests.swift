import XCTest
@testable import OCRCore

final class ChineseSampleBankTests: XCTestCase {
    func testNumberAndEnglishCannotEraseChinese() {
        var bank = ChineseSampleBank()
        XCTAssertTrue(bank.consider(text: "这是中文测试。", confidence: 0.9, seconds: 3))
        let saved = bank.samples
        XCTAssertFalse(bank.consider(text: "28", confidence: 1, seconds: 18))
        XCTAssertFalse(bank.consider(text: "ChatGPT", confidence: 1, seconds: 19))
        XCTAssertEqual(bank.samples, saved)
        XCTAssertEqual(bank.latestChineseText, "这是中文测试。")
        XCTAssertEqual(bank.qualifyingFrames, 1)
    }
    func testDistinctSimplifiedAndTraditionalAreRetained() {
        var bank = ChineseSampleBank()
        bank.consider(text: "这是简体中文测试。", confidence: 0.9, seconds: 2)
        bank.consider(text: "這是繁體中文測試。", confidence: 0.9, seconds: 4)
        XCTAssertEqual(bank.samples.count, 2)
        XCTAssertTrue(bank.diagnosticSamples().contains("这是简体中文测试。"))
        XCTAssertTrue(bank.diagnosticSamples().contains("這是繁體中文測試。"))
    }
    func testWhitespaceDuplicatesAndConfidenceReplacement() {
        var bank = ChineseSampleBank()
        bank.consider(text: "你好\n中国", confidence: 0.5, seconds: 1)
        bank.consider(text: "你好 中国", confidence: 0.9, seconds: 2)
        XCTAssertEqual(bank.samples.count, 1)
        XCTAssertEqual(bank.samples[0].confidence, 0.9)
        XCTAssertEqual(bank.qualifyingFrames, 2)
    }
    func testQualityGateAndSupplementaryHan() {
        var bank = ChineseSampleBank()
        XCTAssertFalse(bank.consider(text: "这是中文测试", confidence: 0.2, seconds: 0))
        XCTAssertFalse(bank.consider(text: "首页", confidence: 0.9, seconds: 0))
        XCTAssertFalse(bank.consider(text: "这是中文测试", confidence: .nan, seconds: 0))
        XCTAssertEqual(ChineseSampleBank.hanCount("𠀀中A28"), 2)
        XCTAssertTrue(bank.samples.isEmpty)
        XCTAssertEqual(bank.hanCandidateFrames, 3)
    }
    func testBoundedRetentionPrefersUsefulText() {
        var bank = ChineseSampleBank()
        for i in 0..<20 { bank.consider(text: "中文测试\(i)", confidence: 0.8, seconds: i) }
        let best = String(repeating: "长段中文内容", count: 100)
        bank.consider(text: best, confidence: 0.95, seconds: 21)
        XCTAssertEqual(bank.samples.count, ChineseSampleBank.capacity)
        XCTAssertTrue(bank.samples.allSatisfy { $0.text.count <= ChineseSampleBank.characterLimit })
        XCTAssertEqual(bank.samples.first?.text.count, ChineseSampleBank.characterLimit)
        XCTAssertLessThanOrEqual(bank.diagnosticSamples().count, 400)
        bank = ChineseSampleBank()
        XCTAssertTrue(bank.samples.isEmpty)
    }
}
