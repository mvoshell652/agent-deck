import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

/// Renders QR codes as PNG data with CoreImage, caching by content.
@MainActor
final class QRCodeRenderer {
    private let context = CIContext()
    private var cache: [String: Data] = [:]

    func png(for text: String) -> Data? {
        if let cached = cache[text] { return cached }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let data = context.pngRepresentation(of: output, format: .RGBA8, colorSpace: colorSpace) else {
            return nil
        }
        if cache.count > 200 { cache.removeAll() }
        cache[text] = data
        return data
    }
}
