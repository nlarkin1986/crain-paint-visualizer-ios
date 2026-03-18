import SwiftUI

struct MagnifyingLoupeView: View {
    let image: UIImage
    let centerInImage: CGPoint
    let sampledHex: String
    var zoomLevel: CGFloat = 3.5
    var diameter: CGFloat = 120

    var body: some View {
        ZStack {
            LoupeCroppedImage(
                image: image,
                centerInImage: centerInImage,
                zoomLevel: zoomLevel,
                diameter: diameter
            )

            LoupeCrosshair(diameter: diameter)

            Circle()
                .stroke(Color(hex: sampledHex), lineWidth: 2)
                .frame(width: diameter - 6, height: diameter - 6)
        }
        .frame(width: diameter, height: diameter)
        .clipShape(Circle())
        .overlay(
            Circle()
                .stroke(.white, lineWidth: 3)
        )
        .shadow(color: .black.opacity(0.4), radius: 8, y: 4)
        .accessibilityHidden(true)
    }
}

/// Renders only the cropped region of the image visible in the loupe,
/// avoiding the cost of laying out the entire image scaled to 3.5x.
private struct LoupeCroppedImage: View {
    let image: UIImage
    let centerInImage: CGPoint
    let zoomLevel: CGFloat
    let diameter: CGFloat

    var body: some View {
        if let cropped = croppedSnippet() {
            Image(uiImage: cropped)
                .resizable()
                .frame(width: diameter, height: diameter)
        } else {
            // Fallback: render full image (should not happen in practice)
            let imageSize = image.size
            let scaledWidth = imageSize.width * zoomLevel
            let scaledHeight = imageSize.height * zoomLevel
            let offsetX = -(centerInImage.x * zoomLevel) + diameter / 2
            let offsetY = -(centerInImage.y * zoomLevel) + diameter / 2

            Image(uiImage: image)
                .resizable()
                .frame(width: scaledWidth, height: scaledHeight)
                .offset(x: offsetX, y: offsetY)
        }
    }

    private func croppedSnippet() -> UIImage? {
        let imageSize = image.size
        guard imageSize.width > 0, imageSize.height > 0 else { return nil }

        // The region of the source image visible in the loupe
        let visibleSide = diameter / zoomLevel
        let cropRect = CGRect(
            x: centerInImage.x - visibleSide / 2,
            y: centerInImage.y - visibleSide / 2,
            width: visibleSide,
            height: visibleSide
        )

        // Clamp to image bounds
        let clampedRect = cropRect.intersection(CGRect(origin: .zero, size: imageSize))
        guard !clampedRect.isEmpty else { return nil }

        // Use CGImage cropping for speed (no CIFilter overhead)
        guard let cgImage = image.cgImage else { return nil }

        // cgImage may be in a different coordinate scale
        let scaleX = CGFloat(cgImage.width) / imageSize.width
        let scaleY = CGFloat(cgImage.height) / imageSize.height
        let pixelRect = CGRect(
            x: clampedRect.origin.x * scaleX,
            y: clampedRect.origin.y * scaleY,
            width: clampedRect.width * scaleX,
            height: clampedRect.height * scaleY
        ).integral

        guard let croppedCG = cgImage.cropping(to: pixelRect) else { return nil }
        return UIImage(cgImage: croppedCG, scale: image.scale, orientation: image.imageOrientation)
    }
}

private struct LoupeCrosshair: View {
    let diameter: CGFloat

    var body: some View {
        let lineLength: CGFloat = 20
        let halfDiameter = diameter / 2

        ZStack {
            Rectangle()
                .fill(.black.opacity(0.4))
                .frame(width: lineLength, height: 1.5)
                .position(x: halfDiameter, y: halfDiameter)

            Rectangle()
                .fill(.white.opacity(0.9))
                .frame(width: lineLength, height: 0.75)
                .position(x: halfDiameter, y: halfDiameter)

            Rectangle()
                .fill(.black.opacity(0.4))
                .frame(width: 1.5, height: lineLength)
                .position(x: halfDiameter, y: halfDiameter)

            Rectangle()
                .fill(.white.opacity(0.9))
                .frame(width: 0.75, height: lineLength)
                .position(x: halfDiameter, y: halfDiameter)
        }
        .frame(width: diameter, height: diameter)
    }
}
