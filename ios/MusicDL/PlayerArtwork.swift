import ImageIO
import UIKit

/// One downsampled image serves both Now Playing and the in-app player.
struct PlayerArtwork {
    let image: UIImage
    let tint: UIColor?

    static func load(from url: URL) async throws -> Self? {
        var request = URLRequest(url: url, timeoutInterval: 12)
        request.cachePolicy = .useProtocolCachePolicy
        let (file, response) = try await URLSession.shared.download(for: request)
        defer { try? FileManager.default.removeItem(at: file) }
        try Task.checkCancellation()
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let bytes = try file.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              bytes > 0, bytes <= 12 * 1024 * 1024,
              let source = CGImageSourceCreateWithURL(file as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: 1200
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return PlayerArtwork(image: UIImage(cgImage: image), tint: dominantColor(in: image))
    }

    static func dominantColor(in image: CGImage) -> UIColor? {
        let side = 24
        var samples = [UInt8](repeating: 0, count: side * side * 4)
        let drew = samples.withUnsafeMutableBytes { buffer -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: buffer.baseAddress, width: side, height: side,
                      bitsPerComponent: 8, bytesPerRow: side * 4, space: space,
                      bitmapInfo: CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drew else { return nil }
        // Quantize first so two complementary regions don't average into gray.
        var bins = Array(repeating: (weight: 0.0, rgb: SIMD3<Double>.zero), count: 64)
        for i in stride(from: 0, to: samples.count, by: 4) where samples[i + 3] >= 200 {
            let alpha = Double(samples[i + 3])
            let rgb = SIMD3(Double(samples[i]), Double(samples[i + 1]), Double(samples[i + 2])) / alpha
            let chroma = max(rgb.x, rgb.y, rgb.z) - min(rgb.x, rgb.y, rgb.z)
            let weight = 0.35 + chroma
            let bin = min(3, Int(rgb.x * 4)) * 16 + min(3, Int(rgb.y * 4)) * 4 + min(3, Int(rgb.z * 4))
            bins[bin].weight += weight
            bins[bin].rgb += rgb * weight
        }
        guard let winner = bins.max(by: { $0.weight < $1.weight }), winner.weight > 0 else { return nil }
        let rgb = winner.rgb / winner.weight
        return UIColor(red: CGFloat(rgb.x), green: CGFloat(rgb.y), blue: CGFloat(rgb.z), alpha: 1)
    }
}
