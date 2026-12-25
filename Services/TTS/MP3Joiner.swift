import Foundation

/// Joins MP3 files into one. Tags and the information frame that states a file's own
/// length are left out, since a player would take the first file's length for the whole.
enum MP3Joiner {
    static func join(_ files: [Data]) -> Data {
        guard files.count > 1 else { return files.first ?? Data() }
        return files.reduce(into: Data()) { $0.append(audioFrames(of: [UInt8]($1))) }
    }

    private static func audioFrames(of bytes: [UInt8]) -> Data {
        var start = 0
        var end = bytes.count
        // ID3v2 at the start: a 10-byte header with its size in four 7-bit bytes
        if bytes.count >= 10, bytes.starts(with: Array("ID3".utf8)) {
            start = 10 + bytes[6...9].reduce(0) { $0 << 7 | Int($1 & 0x7F) }
        }
        // ID3v1 at the end: 128 bytes
        if end >= 128, bytes[(end - 128)...].starts(with: Array("TAG".utf8)) { end -= 128 }
        if start < end, let length = frameLength(bytes, at: start), start + length <= end,
           isInformation(bytes[start..<(start + length)]) {
            start += length
        }
        return start < end ? Data(bytes[start..<end]) : Data()
    }

    /// The Xing or Info mark follows the frame's side information, whose size depends on
    /// the version and the channels; a VBRI mark is always 36 bytes in.
    private static func isInformation(_ frame: ArraySlice<UInt8>) -> Bool {
        let bytes = Array(frame.prefix(44))
        func mark(at offset: Int) -> String {
            offset + 4 <= bytes.count ? String(decoding: bytes[offset..<(offset + 4)], as: UTF8.self) : ""
        }
        let isVersion1 = bytes[1] >> 3 & 3 == 3
        let isMono = bytes[3] >> 6 == 3
        let sideInformation = isVersion1 ? (isMono ? 17 : 32) : (isMono ? 9 : 17)
        return ["Xing", "Info"].contains(mark(at: 4 + sideInformation)) || mark(at: 36) == "VBRI"
    }

    /// The length of the Layer III frame at `offset`, from its 4-byte header.
    private static func frameLength(_ bytes: [UInt8], at offset: Int) -> Int? {
        guard offset + 4 <= bytes.count, bytes[offset] == 0xFF, bytes[offset + 1] & 0xE6 == 0xE2 else { return nil }
        let version = Int(bytes[offset + 1] >> 3 & 3)  // 0: 2.5, 2: 2, 3: 1
        let isVersion1 = version == 3
        let kbps = isVersion1
            ? [0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320, 0]
            : [0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160, 0]
        let bitrate = kbps[Int(bytes[offset + 2] >> 4)] * 1000
        let rateIndex = Int(bytes[offset + 2] >> 2 & 3)
        guard version != 1, bitrate > 0, rateIndex < 3 else { return nil }
        let sampleRate = [44100, 48000, 32000][rateIndex] / (version == 3 ? 1 : version == 2 ? 2 : 4)
        let padding = Int(bytes[offset + 2] >> 1 & 1)
        return (isVersion1 ? 144 : 72) * bitrate / sampleRate + padding
    }
}
