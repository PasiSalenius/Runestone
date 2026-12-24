import TreeSitter

final class TreeSitterDataInput {
    fileprivate let bytes: UnsafeBufferPointer<CChar>
    fileprivate let isCancelled: () -> Bool
    private let encoding: TSInputEncoding

    init(bytes: UnsafeBufferPointer<CChar>, encoding: TSInputEncoding, isCancelled: @escaping () -> Bool) {
        self.bytes = bytes
        self.encoding = encoding
        self.isCancelled = isCancelled
    }

    func makeTSInput() -> TSInput {
        TSInput(payload: Unmanaged.passUnretained(self).toOpaque(), read: read, encoding: encoding, decode: nil)
    }

    func makeTSParseOptions() -> TSParseOptions {
        TSParseOptions(payload: Unmanaged.passUnretained(self).toOpaque(), progress_callback: shouldCancel)
    }
}

private func read(payload: UnsafeMutableRawPointer?,
                  byteIndex: UInt32,
                  position: TSPoint,
                  bytesRead: UnsafeMutablePointer<UInt32>?) -> UnsafePointer<CChar>? {
    let input: TreeSitterDataInput = Unmanaged.fromOpaque(payload!).takeUnretainedValue()
    let offset = min(Int(byteIndex), input.bytes.count)
    bytesRead?.pointee = UInt32(input.bytes.count - offset)
    return input.bytes.baseAddress.map { $0 + offset }
}

private func shouldCancel(state: UnsafeMutablePointer<TSParseState>?) -> Bool {
    let input: TreeSitterDataInput = Unmanaged.fromOpaque(state!.pointee.payload).takeUnretainedValue()
    return input.isCancelled()
}
