@testable import Runestone
import TestTreeSitterLanguages
import XCTest

final class TextViewStateTests: XCTestCase {
    private let javaScript = TreeSitterLanguage(tree_sitter_javascript(), highlightsQuery: .init(string: "(identifier) @variable (string) @string"))

    // Every token is an error in JavaScript, and tree-sitter copies all the earlier ones for each new token.
    private let slowText = String(repeating: ") x\n", count: 300_000)

    func testStateMatchesStateWithoutTimeout() throws {
        let text = "let 👨‍👩‍👧 = \"😀\";\r\n\tlet ä = [b, \"c\"];\r\n\tfoo(\"👍🏽\", bar);"
        let expected = TextViewState(text: text, language: javaScript)
        let state = try XCTUnwrap(TextViewState(text: text, language: javaScript, parsingTimeout: 60) { false })

        XCTAssertEqual(state.stringView.string, expected.stringView.string)
        XCTAssertEqual(state.lineManager.lineCount, expected.lineManager.lineCount)
        XCTAssertEqual(state.lineManager.contentHeight, expected.lineManager.contentHeight)
        XCTAssertEqual(state.lengthOfLongestLine, expected.lengthOfLongestLine)
        XCTAssertEqual(state.detectedLineEndings, .crlf)
        guard case .tab = state.detectedIndentStrategy else {
            return XCTFail("Expected tabs to be detected")
        }
        XCTAssertFalse(try captures(in: state).isEmpty)
        XCTAssertEqual(try captures(in: state), try captures(in: expected))
    }

    func testEmptyText() throws {
        let state = try XCTUnwrap(TextViewState(text: "", language: javaScript, parsingTimeout: 60) { false })
        XCTAssertTrue(state.languageMode is TreeSitterInternalLanguageMode)
        XCTAssertEqual(state.lineManager.lineCount, 1)
    }

    func testCancelledBeforeParsing() {
        XCTAssertNil(TextViewState(text: "let a = 1;", language: javaScript, parsingTimeout: 60) { true })
    }

    func testTimeoutFallsBackToPlainText() throws {
        let state = try XCTUnwrap(TextViewState(text: slowText, language: javaScript, parsingTimeout: 0.5) { false })

        XCTAssertTrue(state.languageMode is PlainTextInternalLanguageMode)
        XCTAssertEqual(state.stringView.string as String, slowText)
        XCTAssertEqual(state.lineManager.lineCount, 300_001)
        XCTAssertEqual(state.lengthOfLongestLine, 4)
        XCTAssertEqual(state.detectedLineEndings, .lf)
    }

    func testCancellingSlowParse() {
        var cancelDate: Date?
        let start = Date()
        let state = TextViewState(text: slowText, language: javaScript, parsingTimeout: 60) {
            if Date().timeIntervalSince(start) >= 5, cancelDate == nil {
                cancelDate = Date()
            }
            return cancelDate != nil
        }
        XCTAssertNil(state)
        guard let cancelDate else {
            return XCTFail("Expected the parse to be slow")
        }
        XCTAssertLessThan(Date().timeIntervalSince(cancelDate), 0.5)
    }

    private func captures(in state: TextViewState) throws -> [String] {
        let languageMode = try XCTUnwrap(state.languageMode as? TreeSitterInternalLanguageMode)
        let range = ByteRange(utf16Range: NSRange(location: 0, length: state.stringView.string.length))
        return languageMode.captures(in: range).map { "\($0.name) \($0.byteRange)" }
    }
}
