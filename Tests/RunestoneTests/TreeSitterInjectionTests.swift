@testable import Runestone
import TestTreeSitterLanguages
import XCTest

final class TreeSitterInjectionTests: XCTestCase {
    func testEachInjectedRangeIsHighlighted() {
        let lines = (0 ..< 3).map { "x = [\($0)];" }
        let languageMode = makeLanguageMode(language: .javaScriptWithJSON, text: lines.joined(separator: "\n"))
        for (index, line) in lines.enumerated() {
            let captures = languageMode.captures(in: byteRange(ofLineAt: index, in: lines))
            let numbers = captures.filter { $0.name == "number" }
            XCTAssertEqual(numbers.count, 1)
            let location = (line as NSString).range(of: "\(index)").location
            let expectedStart = byteRange(ofLineAt: index, in: lines).location + ByteCount(location * 2)
            XCTAssertEqual(numbers.first?.byteRange.location, expectedStart)
        }
    }

    func testTwoLevelsOfInjection() {
        let text = "<p>a</p><script>x = [1, 2];</script><script>y = [3];</script>"
        let languageMode = makeLanguageMode(language: .htmlWithJavaScript, text: text)
        let captures = languageMode.captures(in: ByteRange(utf16Range: NSRange(location: 0, length: text.utf16.count)))
        XCTAssertEqual(captures.filter { $0.name == "number" }.count, 3)
        XCTAssertEqual(captures.filter { $0.name == "variable" }.count, 2)
    }

    func testInjectedRangesAfterEdit() {
        let lines = ["x = [1];", "x = [2];", "x = [3];"]
        let stringView = StringView(string: lines.joined(separator: "\n"))
        let lineManager = LineManager(stringView: stringView)
        lineManager.rebuild()
        let provider = LanguageProvider()
        let delegate = LanguageModeDelegate(stringView: stringView)
        let languageMode = TreeSitterInternalLanguageMode(
            language: TreeSitterLanguage.javaScriptWithJSON.internalLanguage,
            languageProvider: provider,
            stringView: stringView,
            lineManager: lineManager)
        languageMode.delegate = delegate
        languageMode.parse(stringView.string)

        stringView.string = "x = [1];\nx = [2, 5];\nx = [3];"
        lineManager.rebuild()
        let editLocation = ("x = [1];\nx = [2" as NSString).length
        _ = languageMode.textDidChange(TextChange(
            byteRange: ByteRange(utf16Range: NSRange(location: editLocation, length: 0)),
            bytesAdded: ByteCount(6),
            oldEndLinePosition: LinePosition(row: 1, column: 6),
            startLinePosition: LinePosition(row: 1, column: 6),
            newEndLinePosition: LinePosition(row: 1, column: 9)))

        let captures = languageMode.captures(in: ByteRange(utf16Range: NSRange(location: 0, length: stringView.string.length)))
        let numbers = captures.filter { $0.name == "number" }.compactMap { stringView.substring(in: NSRange($0.byteRange)) }
        XCTAssertEqual(numbers, ["1", "2", "5", "3"])
    }

    func testCancellingStopsParsingInjectedLanguages() {
        let text = (0 ..< 1_000).map { "x = [\($0)];" }.joined(separator: "\n")
        let stringView = StringView(string: text)
        let lineManager = LineManager(stringView: stringView)
        lineManager.rebuild()
        let provider = LanguageProvider()
        let languageMode = TreeSitterInternalLanguageMode(
            language: TreeSitterLanguage.javaScriptWithJSON.internalLanguage,
            languageProvider: provider,
            stringView: stringView,
            lineManager: lineManager)

        XCTAssertFalse(languageMode.parse(text as NSString) { provider.requestCount >= 10 })
        XCTAssertEqual(provider.requestCount, 10)
        XCTAssertFalse(languageMode.canHighlight)

        XCTAssertTrue(languageMode.parse(text as NSString) { false })
        XCTAssertEqual(provider.requestCount, 1_010)
        let captures = languageMode.captures(in: ByteRange(utf16Range: NSRange(location: 0, length: text.utf16.count)))
        XCTAssertEqual(captures.filter { $0.name == "number" }.count, 1_000)
    }

    func testCancellationIsCheckedWhenNothingMatchesInjectionsQuery() {
        let text = String(repeating: "x;\n", count: 10_000)
        func checkCount(language: TreeSitterLanguage) -> Int {
            var count = 0
            _ = TextViewState(text: text, language: language, languageProvider: LanguageProvider(), parsingTimeout: 60) {
                count += 1
                return false
            }
            return count
        }
        let checkCountWithoutQuery = checkCount(language: TreeSitterLanguage(tree_sitter_javascript()))
        XCTAssertGreaterThan(checkCount(language: .javaScriptWithJSON), checkCountWithoutQuery + 100)
    }

    func testManyInjectedRangesPerformance() {
        let lines = (0 ..< 5_000).map { "x = [\"content_delta\", \($0), [\"some streamed text\", true, null]];" }
        let text = lines.joined(separator: "\n")
        measure {
            let languageMode = makeLanguageMode(language: .javaScriptWithJSON, text: text)
            for index in 0 ..< 60 {
                _ = languageMode.captures(in: byteRange(ofLineAt: index, in: lines))
            }
        }
    }
}

private extension TreeSitterInjectionTests {
    private func makeLanguageMode(language: TreeSitterLanguage, text: String) -> TreeSitterInternalLanguageMode {
        let stringView = StringView(string: text)
        let lineManager = LineManager(stringView: stringView)
        lineManager.rebuild()
        let languageMode = TreeSitterInternalLanguageMode(
            language: language.internalLanguage,
            languageProvider: LanguageProvider(),
            stringView: stringView,
            lineManager: lineManager)
        languageMode.parse(text as NSString)
        return languageMode
    }

    private func byteRange(ofLineAt index: Int, in lines: [String]) -> ByteRange {
        let location = lines[..<index].reduce(0) { $0 + $1.utf16.count + 1 }
        return ByteRange(utf16Range: NSRange(location: location, length: lines[index].utf16.count))
    }
}

private final class LanguageProvider: TreeSitterLanguageProvider {
    private let javaScript = TreeSitterLanguage.javaScriptWithJSON
    private let json = TreeSitterLanguage(tree_sitter_json(), highlightsQuery: .init(string: "(number) @number"))

    private(set) var requestCount = 0

    func treeSitterLanguage(named languageName: String) -> TreeSitterLanguage? {
        requestCount += 1
        switch languageName {
        case "javascript":
            return javaScript
        case "json":
            return json
        default:
            return nil
        }
    }
}

private final class LanguageModeDelegate: TreeSitterLanguageModeDelegate {
    private let stringView: StringView

    init(stringView: StringView) {
        self.stringView = stringView
    }

    func treeSitterLanguageMode(_ languageMode: TreeSitterInternalLanguageMode, bytesAt byteIndex: ByteCount) -> TreeSitterTextProviderResult? {
        guard byteIndex < stringView.string.byteCount else {
            return nil
        }
        let byteRange = ByteRange(from: byteIndex, to: stringView.string.byteCount)
        return stringView.bytes(in: byteRange).map { TreeSitterTextProviderResult(bytes: $0.bytes, length: UInt32($0.length.value)) }
    }
}

private extension TreeSitterLanguage {
    static var javaScriptWithJSON: TreeSitterLanguage {
        TreeSitterLanguage(
            tree_sitter_javascript(),
            highlightsQuery: .init(string: "(identifier) @variable"),
            injectionsQuery: .init(string: "(assignment_expression right: (array) @injection.content (#set! injection.language \"json\"))"))
    }

    static var htmlWithJavaScript: TreeSitterLanguage {
        TreeSitterLanguage(
            tree_sitter_html(),
            highlightsQuery: .init(string: "(tag_name) @tag"),
            injectionsQuery: .init(string: "(script_element (raw_text) @injection.content (#set! injection.language \"javascript\"))"))
    }
}
