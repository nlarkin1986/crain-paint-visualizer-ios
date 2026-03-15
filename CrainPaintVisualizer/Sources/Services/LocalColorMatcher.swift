import Foundation

struct LocalColorMatcher {

    static func findClosestColors(
        hex: String,
        in colors: [PaintColor],
        limit: Int = 5
    ) -> [ColorMatchResult] {
        let targetLAB = hexToLAB(hex)

        var scored: [(color: PaintColor, deltaE: Double)] = []
        scored.reserveCapacity(colors.count)

        for color in colors {
            let lab = hexToLAB(color.hex)
            let dE = deltaE76(targetLAB, lab)
            scored.append((color, dE))
        }

        scored.sort { $0.deltaE < $1.deltaE }

        return scored.prefix(limit).map { entry in
            let confidence = max(0, min(100, Int(100.0 - entry.deltaE * 2.0)))
            return ColorMatchResult(
                id: "\(entry.color.brand.rawValue)-\(entry.color.number)",
                color: entry.color,
                confidence: confidence,
                rationale: String(format: "ΔE %.1f — local match", entry.deltaE)
            )
        }
    }

    // MARK: - CIE76 Delta E

    private static func deltaE76(_ a: (L: Double, a: Double, b: Double), _ b: (L: Double, a: Double, b: Double)) -> Double {
        let dL = a.L - b.L
        let da = a.a - b.a
        let db = a.b - b.b
        return (dL * dL + da * da + db * db).squareRoot()
    }

    // MARK: - Color Space Conversion

    private static func hexToLAB(_ hex: String) -> (L: Double, a: Double, b: Double) {
        let rgb = hexToLinearRGB(hex)
        let xyz = linearRGBToXYZ(rgb)
        return xyzToLAB(xyz)
    }

    private static func hexToLinearRGB(_ hex: String) -> (r: Double, g: Double, b: Double) {
        let cleaned = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else {
            return (0.5, 0.5, 0.5)
        }
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        return (sRGBToLinear(r), sRGBToLinear(g), sRGBToLinear(b))
    }

    private static func sRGBToLinear(_ c: Double) -> Double {
        c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }

    private static func linearRGBToXYZ(_ rgb: (r: Double, g: Double, b: Double)) -> (x: Double, y: Double, z: Double) {
        let x = 0.4124564 * rgb.r + 0.3575761 * rgb.g + 0.1804375 * rgb.b
        let y = 0.2126729 * rgb.r + 0.7151522 * rgb.g + 0.0721750 * rgb.b
        let z = 0.0193339 * rgb.r + 0.1191920 * rgb.g + 0.9503041 * rgb.b
        return (x, y, z)
    }

    private static func xyzToLAB(_ xyz: (x: Double, y: Double, z: Double)) -> (L: Double, a: Double, b: Double) {
        // D65 reference white
        let xn = 0.95047
        let yn = 1.00000
        let zn = 1.08883

        let fx = labF(xyz.x / xn)
        let fy = labF(xyz.y / yn)
        let fz = labF(xyz.z / zn)

        let L = 116.0 * fy - 16.0
        let a = 500.0 * (fx - fy)
        let b = 200.0 * (fy - fz)
        return (L, a, b)
    }

    private static func labF(_ t: Double) -> Double {
        let delta: Double = 6.0 / 29.0
        if t > delta * delta * delta {
            return pow(t, 1.0 / 3.0)
        }
        return t / (3.0 * delta * delta) + 4.0 / 29.0
    }
}
