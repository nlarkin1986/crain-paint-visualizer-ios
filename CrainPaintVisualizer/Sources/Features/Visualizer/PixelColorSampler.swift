import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit

struct PixelColorSampler {

    private static let context = CIContext(options: [.workingColorSpace: NSNull()])

    /// Sample a single pixel color from a UIImage (convenience — creates CIImage each call).
    static func samplePixelColor(from image: UIImage, at normalizedPoint: CGPoint) -> String? {
        guard let ciImage = CIImage(image: image) else { return nil }
        return samplePixelColor(from: ciImage, imageSize: image.size, at: normalizedPoint)
    }

    /// Sample a single pixel color using a pre-cached CIImage (avoids repeated CIImage creation).
    static func samplePixelColor(
        from ciImage: CIImage?,
        imageSize: CGSize,
        at normalizedPoint: CGPoint
    ) -> String? {
        guard let ciImage else { return nil }
        let extent = ciImage.extent.integral
        guard !extent.isEmpty else { return nil }

        let pixelX = extent.origin.x + extent.width * normalizedPoint.x
        let pixelY = extent.origin.y + extent.height * (1.0 - normalizedPoint.y)
        let sampleRect = CGRect(x: pixelX, y: pixelY, width: 1, height: 1).intersection(extent)
        guard !sampleRect.isEmpty else { return nil }

        return averageHex(from: ciImage, rect: sampleRect)
    }

    static func sampleAverageColor(
        from image: UIImage,
        around normalizedPoint: CGPoint,
        radius: Double = 0.015
    ) -> String? {
        guard let ciImage = CIImage(image: image) else { return nil }
        let extent = ciImage.extent.integral
        guard !extent.isEmpty else { return nil }

        let centerX = extent.origin.x + extent.width * normalizedPoint.x
        let centerY = extent.origin.y + extent.height * (1.0 - normalizedPoint.y)
        let side = max(extent.width, extent.height) * radius * 2
        let sampleRect = CGRect(
            x: centerX - side / 2,
            y: centerY - side / 2,
            width: side,
            height: side
        ).intersection(extent)
        guard !sampleRect.isEmpty else { return nil }

        return averageHex(from: ciImage, rect: sampleRect)
    }

    private static func averageHex(from ciImage: CIImage, rect: CGRect) -> String? {
        let filter = CIFilter.areaAverage()
        filter.inputImage = ciImage.cropped(to: rect)
        filter.extent = rect

        guard let output = filter.outputImage else { return nil }

        var rgba = [UInt8](repeating: 0, count: 4)
        context.render(
            output,
            toBitmap: &rgba,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: nil
        )

        return String(format: "%02X%02X%02X", rgba[0], rgba[1], rgba[2])
    }
}
