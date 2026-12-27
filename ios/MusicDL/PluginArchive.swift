// Adapted from Wow-CaiCai/Coda v0.1.7, 1e8deb626ff2b2d270bd967a2a9e1c8f674b8c4c.
// Copyright Coda contributors. AGPL-3.0, see LICENSE and ios/NOTICE.md.
// Unora changes: restricted capabilities, bounded in-memory decoding and no extraction.
import CryptoKit
import Foundation
import zlib

/// Reads `.codaplugin` packages (zip, stored or deflated entries) without any
/// third-party code, and digests an unpacked plugin the same way on every
/// device, so approval and author signatures do not depend on how it was zipped.
enum PluginArchive {
    static let sizeLimit = 512 * 1024
    static let signatureFile = "coda.sig.json"

    enum Failure: LocalizedError, Equatable {
        case notZip
        case tooLarge
        case unsupported(String)
        case unsafePath(String)
        case corrupt(String)

        var errorDescription: String? {
            switch self {
            case .notZip: String(localized: "不是有效的插件包")
            case .tooLarge: String(localized: "插件包超过 512 KB")
            case .unsupported(let detail): String(localized: "插件包使用了不支持的格式：\(detail)")
            case .unsafePath(let path): String(localized: "插件包含有不安全的路径：\(path)")
            case .corrupt(let detail): String(localized: "插件包已损坏：\(detail)")
            }
        }
    }

    /// An author's Ed25519 signature over `digest(of:)`.
    struct Signature: Codable, Equatable, Sendable {
        /// Raw 32-byte public key, base64.
        var publicKey: String
        /// Signature over the UTF-8 hex digest, base64.
        var signature: String

        func verifies(digest: String) -> Bool {
            guard let keyData = Data(base64Encoded: publicKey), let signatureData = Data(base64Encoded: signature),
                  let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData) else { return false }
            return key.isValidSignature(signatureData, for: Data(digest.utf8))
        }
    }

    // MARK: Zip

    struct Entry {
        let name: String
        let method: UInt16
        let compressedSize: Int
        let size: Int
        let localOffset: Int
        let crc: UInt32
    }

    static func centralDirectory(_ data: Data) throws -> [Entry] {
        let bytes = [UInt8](data)
        guard bytes.count >= 22 else { throw Failure.notZip }
        var end = -1
        var index = bytes.count - 22
        let lowest = max(0, bytes.count - 22 - 65_535)
        while index >= lowest {
            if bytes[index] == 0x50, bytes[index + 1] == 0x4b, bytes[index + 2] == 0x05, bytes[index + 3] == 0x06 { end = index; break }
            index -= 1
        }
        guard end >= 0 else { throw Failure.notZip }
        let count = Int(u16(bytes, end + 10))
        var offset = Int(u32(bytes, end + 16))
        guard count <= 12, offset != 0xffff_ffff else { throw Failure.unsupported("zip64") }
        var entries: [Entry] = []
        for _ in 0..<count {
            guard offset + 46 <= bytes.count, u32(bytes, offset) == 0x0201_4b50 else { throw Failure.corrupt("central directory") }
            let flags = u16(bytes, offset + 8)
            guard flags & 0x1 == 0 else { throw Failure.unsupported("encrypted") }
            let method = u16(bytes, offset + 10)
            let crc = u32(bytes, offset + 16)
            let compressed = Int(u32(bytes, offset + 20))
            let size = Int(u32(bytes, offset + 24))
            let nameLength = Int(u16(bytes, offset + 28))
            let extraLength = Int(u16(bytes, offset + 30))
            let commentLength = Int(u16(bytes, offset + 32))
            let local = Int(u32(bytes, offset + 42))
            guard offset + 46 + nameLength <= bytes.count else { throw Failure.corrupt("name") }
            let name = String(decoding: bytes[(offset + 46)..<(offset + 46 + nameLength)], as: UTF8.self)
            entries.append(Entry(name: name, method: method, compressedSize: compressed, size: size, localOffset: local, crc: crc))
            offset += 46 + nameLength + extraLength + commentLength
        }
        return entries
    }

    static func contents(of entry: Entry, in data: Data) throws -> Data {
        let bytes = data
        let start = data.startIndex + entry.localOffset
        guard entry.localOffset + 30 <= data.count,
              data.withUnsafeBytes({ $0.loadUnaligned(fromByteOffset: entry.localOffset, as: UInt32.self) }).littleEndian == 0x0403_4b50 else {
            throw Failure.corrupt("local header")
        }
        let nameLength = Int(UInt16(bytes[start + 26]) | UInt16(bytes[start + 27]) << 8)
        let extraLength = Int(UInt16(bytes[start + 28]) | UInt16(bytes[start + 29]) << 8)
        let localName = entry.localOffset + 30
        guard localName + nameLength <= data.count, entry.name.utf8.elementsEqual(bytes[(data.startIndex + localName)..<(data.startIndex + localName + nameLength)]),
              bytes[start + 6] & 1 == 0, (UInt16(bytes[start + 8]) | (UInt16(bytes[start + 9]) << 8)) == entry.method else {
            throw Failure.corrupt("local header mismatch")
        }
        let body = entry.localOffset + 30 + nameLength + extraLength
        guard body + entry.compressedSize <= data.count else { throw Failure.corrupt(entry.name) }
        let raw = data.subdata(in: (data.startIndex + body)..<(data.startIndex + body + entry.compressedSize))
        let content: Data
        switch entry.method {
        case 0: content = raw
        case 8:
            guard entry.size <= sizeLimit else { throw Failure.tooLarge }
            var stream = z_stream()
            guard inflateInit2_(&stream, -MAX_WBITS, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size)) == Z_OK else { throw Failure.corrupt(entry.name) }
            defer { inflateEnd(&stream) }
            var output = Data(count: entry.size + 1)
            let code = raw.withUnsafeBytes { (input: UnsafeRawBufferPointer) in
                output.withUnsafeMutableBytes { (buffer: UnsafeMutableRawBufferPointer) -> Int32 in
                    stream.next_in = UnsafeMutablePointer(mutating: input.bindMemory(to: Bytef.self).baseAddress)
                    stream.avail_in = uInt(input.count)
                    stream.next_out = buffer.bindMemory(to: Bytef.self).baseAddress
                    stream.avail_out = uInt(buffer.count)
                    return inflate(&stream, Z_FINISH)
                }
            }
            guard code == Z_STREAM_END, stream.total_out == UInt(entry.size), stream.avail_in == 0 else { throw Failure.corrupt(entry.name) }
            content = Data(output.prefix(entry.size))
        default: throw Failure.unsupported("method \(entry.method)")
        }
        guard content.count == entry.size, crc32(content) == entry.crc else { throw Failure.corrupt(entry.name) }
        return content
    }

    private static func u16(_ bytes: [UInt8], _ offset: Int) -> UInt16 { UInt16(bytes[offset]) | UInt16(bytes[offset + 1]) << 8 }
    private static func u32(_ bytes: [UInt8], _ offset: Int) -> UInt32 {
        UInt32(bytes[offset]) | UInt32(bytes[offset + 1]) << 8 | UInt32(bytes[offset + 2]) << 16 | UInt32(bytes[offset + 3]) << 24
    }

    static func crc32(_ data: Data) -> UInt32 {
        data.withUnsafeBytes { buffer in
            UInt32(zlibCRC(buffer))
        }
    }
}

private func zlibCRC(_ buffer: UnsafeRawBufferPointer) -> UInt {
    guard let base = buffer.bindMemory(to: Bytef.self).baseAddress else { return UInt(zlib.crc32(0, nil, 0)) }
    return UInt(zlib.crc32(0, base, uInt(buffer.count)))
}
