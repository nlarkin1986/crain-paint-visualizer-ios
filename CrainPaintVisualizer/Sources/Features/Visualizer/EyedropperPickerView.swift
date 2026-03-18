import SwiftUI

struct EyedropperPickerView: View {
    @Environment(Theme.self) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let image: UIImage
    let onConfirm: (_ normalizedPoint: CGPoint, _ sampledHex: String) -> Void
    let onCancel: () -> Void

    @State private var touchLocation: CGPoint?
    @State private var liveSampledHex = "888888"
    @State private var imageDisplayRect: CGRect = .zero
    @State private var currentViewSize: CGSize = .zero
    @AccessibilityFocusState private var loupeIsFocused: Bool

    /// Cached CIImage to avoid re-creating from UIImage on every drag frame
    @State private var cachedCIImage: CIImage?

    private let loupeDiameter: CGFloat = 130
    private let loupeOffset: CGFloat = 80

    var body: some View {
        GeometryReader { geometry in
            let viewSize = geometry.size

            ZStack {
                EyedropperImageLayer(image: image, viewSize: viewSize)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                touchLocation = value.location
                                updateSampledColor(at: value.location, viewSize: viewSize)
                            }
                    )

                if let touch = touchLocation {
                    let loupeCenter = loupePosition(for: touch, in: viewSize)

                    MagnifyingLoupeView(
                        image: image,
                        centerInImage: viewPointToImagePoint(touch, viewSize: viewSize),
                        sampledHex: liveSampledHex,
                        diameter: loupeDiameter
                    )
                    .position(loupeCenter)
                    .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                    .accessibilityFocused($loupeIsFocused)
                    .accessibilityLabel("Color eyedropper")
                    .accessibilityValue("#\(liveSampledHex)")

                    EyedropperCrosshairOverlay(point: touch, size: viewSize)
                }
            }
            .onAppear {
                currentViewSize = viewSize
                cachedCIImage = CIImage(image: image)
                let center = CGPoint(x: viewSize.width / 2, y: viewSize.height / 2)
                touchLocation = center
                updateSampledColor(at: center, viewSize: viewSize)
                computeImageDisplayRect(viewSize: viewSize)
            }
            .onChange(of: viewSize) { _, newSize in
                currentViewSize = newSize
                computeImageDisplayRect(viewSize: newSize)
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            topBar
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            confirmBar
        }
        .ignoresSafeArea(edges: .vertical)
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            Button("Cancel", systemImage: "xmark", action: onCancel)
                .labelStyle(.iconOnly)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)

            Spacer()

            VStack(spacing: 2) {
                Text("Pick a color")
                    .font(theme.label.weight(.semibold))
                    .foregroundStyle(.white)
                Text("Drag to find the exact color")
                    .font(theme.captionSmall)
                    .foregroundStyle(.white.opacity(0.7))
            }

            Spacer()

            Color.clear
                .frame(width: 44, height: 44)
        }
        .padding(.horizontal, theme.space16)
        .padding(.top, theme.space8)
        .padding(.bottom, theme.space8)
        .background(
            LinearGradient(
                colors: [.black.opacity(0.6), .black.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    // MARK: - Confirm Bar

    private var confirmBar: some View {
        VStack(spacing: theme.space12) {
            HStack(spacing: theme.space12) {
                RoundedRectangle(cornerRadius: theme.radiusSmall)
                    .fill(Color(hex: liveSampledHex))
                    .frame(width: 44, height: 44)
                    .overlay(
                        RoundedRectangle(cornerRadius: theme.radiusSmall)
                            .stroke(.white.opacity(0.3), lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text("Selected color")
                        .font(theme.micro.weight(.bold))
                        .tracking(0.6)
                        .foregroundStyle(.white.opacity(0.7))
                    Text("#\(liveSampledHex)")
                        .font(theme.monoLabel)
                        .foregroundStyle(.white)
                }

                Spacer()
            }

            AppButton("Confirm Color", variant: .primary, icon: "checkmark.circle") {
                guard let touch = touchLocation else { return }
                let normalized = viewPointToNormalized(touch, viewSize: currentViewSize)
                onConfirm(normalized, liveSampledHex)
            }
            .accessibilityIdentifier("eyedropper.confirmColor")
        }
        .padding(.horizontal, theme.space16)
        .padding(.top, theme.space16)
        .padding(.bottom, theme.space24)
        .background(
            LinearGradient(
                colors: [.black.opacity(0), .black.opacity(0.7)],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    // MARK: - Coordinate Conversion

    private func computeImageDisplayRect(viewSize: CGSize) {
        let imageSize = image.size
        guard imageSize.width > 0, imageSize.height > 0 else { return }
        let scale = max(viewSize.width / imageSize.width, viewSize.height / imageSize.height)
        let displayedWidth = imageSize.width * scale
        let displayedHeight = imageSize.height * scale
        imageDisplayRect = CGRect(
            x: (viewSize.width - displayedWidth) / 2,
            y: (viewSize.height - displayedHeight) / 2,
            width: displayedWidth,
            height: displayedHeight
        )
    }

    private func viewPointToNormalized(_ point: CGPoint, viewSize: CGSize) -> CGPoint {
        let imageSize = image.size
        guard imageSize.width > 0, imageSize.height > 0 else {
            return CGPoint(x: 0.5, y: 0.5)
        }
        let scale = max(viewSize.width / imageSize.width, viewSize.height / imageSize.height)
        let displayedWidth = imageSize.width * scale
        let displayedHeight = imageSize.height * scale
        let xInset = (displayedWidth - viewSize.width) / 2
        let yInset = (displayedHeight - viewSize.height) / 2

        let normalizedX = max(0, min(1, (point.x + xInset) / displayedWidth))
        let normalizedY = max(0, min(1, (point.y + yInset) / displayedHeight))
        return CGPoint(x: normalizedX, y: normalizedY)
    }

    private func viewPointToImagePoint(_ point: CGPoint, viewSize: CGSize) -> CGPoint {
        let normalized = viewPointToNormalized(point, viewSize: viewSize)
        return CGPoint(
            x: normalized.x * image.size.width,
            y: normalized.y * image.size.height
        )
    }

    private func updateSampledColor(at point: CGPoint, viewSize: CGSize) {
        let normalized = viewPointToNormalized(point, viewSize: viewSize)
        if let hex = PixelColorSampler.samplePixelColor(
            from: cachedCIImage,
            imageSize: image.size,
            at: normalized
        ) {
            liveSampledHex = hex
        }
    }

    // MARK: - Loupe Positioning

    private func loupePosition(for touch: CGPoint, in size: CGSize) -> CGPoint {
        let targetY = touch.y - loupeOffset - loupeDiameter / 2
        let minSafeY = loupeDiameter / 2 + 60 // account for top bar

        let y: CGFloat
        if targetY < minSafeY {
            // Flip below the touch point
            y = touch.y + loupeOffset + loupeDiameter / 2
        } else {
            y = targetY
        }

        let clampedX = max(loupeDiameter / 2 + 8, min(touch.x, size.width - loupeDiameter / 2 - 8))
        return CGPoint(x: clampedX, y: y)
    }
}

/// Extracted as a dedicated view so SwiftUI can diff it independently
/// and skip re-rendering when only the touch position changes.
private struct EyedropperImageLayer: View {
    let image: UIImage
    let viewSize: CGSize

    var body: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: viewSize.width, height: viewSize.height)
            .clipped()
    }
}

/// Extracted crosshair overlay as a dedicated view to avoid rebuilding
/// the parent view hierarchy on every drag frame.
private struct EyedropperCrosshairOverlay: View {
    let point: CGPoint
    let size: CGSize

    var body: some View {
        ZStack {
            Rectangle()
                .fill(.white.opacity(0.3))
                .frame(width: size.width, height: 0.5)
                .position(x: size.width / 2, y: point.y)

            Rectangle()
                .fill(.white.opacity(0.3))
                .frame(width: 0.5, height: size.height)
                .position(x: point.x, y: size.height / 2)
        }
        .allowsHitTesting(false)
    }
}
