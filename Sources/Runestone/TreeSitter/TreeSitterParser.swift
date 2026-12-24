import Foundation
import TreeSitter

protocol TreeSitterParserDelegate: AnyObject {
    func parser(_ parser: TreeSitterParser, bytesAt byteIndex: ByteCount) -> TreeSitterTextProviderResult?
}

final class TreeSitterParser {
    weak var delegate: TreeSitterParserDelegate?
    let encoding: TSInputEncoding
    var language: OpaquePointer? {
        didSet {
            ts_parser_set_language(pointer, language)
        }
    }
    var canParse: Bool {
        language != nil
    }

    private var pointer: OpaquePointer

    init(encoding: TSInputEncoding) {
        self.encoding = encoding
        self.pointer = ts_parser_new()
    }

    deinit {
        ts_parser_delete(pointer)
    }

    func parse(_ string: NSString, oldTree: TreeSitterTree? = nil) -> TreeSitterTree? {
        guard let encodedText = encode(string) else {
            return nil
        }
        return parse(encodedText, oldTree: oldTree)
    }

    /// Returns `nil` when `isCancelled` returns `true` during the parse.
    func parse(_ encodedText: Data, oldTree: TreeSitterTree? = nil, isCancelled: () -> Bool = { false }) -> TreeSitterTree? {
        let newTreePointer = withoutActuallyEscaping(isCancelled) { isCancelled in
            encodedText.withUnsafeBytes { bytes in
                let input = TreeSitterDataInput(bytes: bytes.bindMemory(to: CChar.self), encoding: encoding, isCancelled: isCancelled)
                return withExtendedLifetime(input) {
                    ts_parser_parse_with_options(pointer, oldTree?.pointer, input.makeTSInput(), input.makeTSParseOptions())
                }
            }
        }
        if let newTreePointer = newTreePointer {
            return TreeSitterTree(newTreePointer)
        } else {
            // A cancelled parse would otherwise be resumed by the next one.
            ts_parser_reset(pointer)
            return nil
        }
    }

    func encode(_ string: NSString) -> Data? {
        guard string.length > 0, let stringEncoding = encoding.stringEncoding else {
            return nil
        }
        var usedLength = 0
        guard let buffer = string.getAllBytes(withEncoding: stringEncoding, usedLength: &usedLength) else {
            return nil
        }
        return Data(bytesNoCopy: UnsafeMutableRawPointer(mutating: buffer), count: usedLength, deallocator: .custom { pointer, _ in
            pointer.deallocate()
        })
    }

    func parse(oldTree: TreeSitterTree? = nil) -> TreeSitterTree? {
        let input = TreeSitterTextInput(encoding: encoding) { [weak self] byteIndex, _ in
            if let self = self {
                return self.delegate?.parser(self, bytesAt: byteIndex)
            } else {
                return nil
            }
        }
        let newTreePointer = ts_parser_parse(pointer, oldTree?.pointer, input.makeTSInput())
        input.deallocate()
        if let newTreePointer = newTreePointer {
            return TreeSitterTree(newTreePointer)
        } else {
            return nil
        }
    }

    @discardableResult
    func setIncludedRanges(_ ranges: [TreeSitterTextRange]) -> Bool {
        let rawRanges = ranges.map { $0.rawValue }
        return rawRanges.withUnsafeBufferPointer { rangesPointer in
            ts_parser_set_included_ranges(pointer, rangesPointer.baseAddress, UInt32(rawRanges.count))
        }
    }

    func removeAllIncludedRanges() {
        ts_parser_set_included_ranges(pointer, nil, 0)
    }
}

private extension TSInputEncoding {
    var stringEncoding: String.Encoding? {
        switch self {
        case TSInputEncodingUTF8:
            return .utf8
        case TSInputEncodingUTF16LE:
            return .utf16LittleEndian
        case TSInputEncodingUTF16BE:
            return .utf16BigEndian
        default:
            return nil
        }
    }
}
