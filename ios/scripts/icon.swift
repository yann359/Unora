import AppKit

// Compare the compiled iPhone icon with the checked-in master. Apple's PNG
// optimization may change byte encoding; compare the foreground silhouette.
enum IconCheckError: Error {
    case unreadable(String)
    case unexpectedSilhouette
}

func silhouette(_ path: String) throws -> Set<Int> {
    guard let image = NSImage(contentsOfFile: path),
          let source = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
    else { throw IconCheckError.unreadable(path) }

    let size = 64
    var gray = [UInt8](repeating: 0, count: size * size)
    try gray.withUnsafeMutableBytes { bytes in
        guard let context = CGContext(data: bytes.baseAddress, width: size, height: size,
                                      bitsPerComponent: 8, bytesPerRow: size,
                                      space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue)
        else { throw IconCheckError.unreadable(path) }
        context.interpolationQuality = .high
        context.draw(source, in: CGRect(x: 0, y: 0, width: CGFloat(size), height: CGFloat(size)))
    }
    let midpoint = (Int(gray.max()!) + Int(gray.min()!)) / 2
    return Set(gray.indices.filter { Int(gray[$0]) > midpoint })
}

let expected = try silhouette(CommandLine.arguments[1])
let compiled = try silhouette(CommandLine.arguments[2])
let overlap = Double(expected.intersection(compiled).count) / Double(expected.union(compiled).count)
guard overlap > 0.88 else { throw IconCheckError.unexpectedSilhouette }
print("Verified compiled Unora icon. Foreground overlap: \(overlap)")
