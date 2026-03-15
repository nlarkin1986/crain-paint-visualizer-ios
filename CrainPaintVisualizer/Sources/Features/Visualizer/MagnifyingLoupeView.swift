import SwiftUI

struct MagnifyingLoupeView: View {
    let image: UIImage
    let centerInImage: CGPoint
    let sampledHex: String
    var zoomLevel: CGFloat = 3.5
    var diameter: CGFloat = 120

    var body: some View {
        let imageSize = image.size
        let scaledWidth = imageSize.width * zoomLevel
        let scaledHeight = imageSize.height * zoomLevel
        let offsetX = -(centerInImage.x * zoomLevel) + diameter / 2
        let offsetY = -(centerInImage.y * zoomLevel) + diameter / 2

        ZStack {
            Image(uiImage: image)
                .resizable()
                .frame(width: scaledWidth, height: scaledHeight)
                .offset(x: offsetX, y: offsetY)

            crosshair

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

    private var crosshair: some View {
        let lineLength: CGFloat = 20
        let halfDiameter = diameter / 2

        return ZStack {
            // Horizontal line
            Rectangle()
                .fill(.black.opacity(0.4))
                .frame(width: lineLength, height: 1.5)
                .position(x: halfDiameter, y: halfDiameter)

            Rectangle()
                .fill(.white.opacity(0.9))
                .frame(width: lineLength, height: 0.75)
                .position(x: halfDiameter, y: halfDiameter)

            // Vertical line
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
