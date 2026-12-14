import SwiftUI
import UIKit

@main
struct ColorLabApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct HSB: Codable, Hashable {
    var h: Double // 0...1
    var s: Double
    var b: Double

    var color: Color { Color(hue: h, saturation: s, brightness: b) }

    init(h: Double, s: Double, b: Double) {
        self.h = h - floor(h)
        self.s = min(max(s, 0), 1)
        self.b = min(max(b, 0), 1)
    }

    init(_ color: Color) {
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        UIColor(color).getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        self.init(h: Double(h), s: Double(s), b: Double(b))
    }

    var rgb: (r: Int, g: Int, b: Int) {
        var r: CGFloat = 0, g: CGFloat = 0, bl: CGFloat = 0, a: CGFloat = 0
        UIColor(hue: h, saturation: s, brightness: b, alpha: 1).getRed(&r, green: &g, blue: &bl, alpha: &a)
        return (Int((r * 255).rounded()), Int((g * 255).rounded()), Int((bl * 255).rounded()))
    }

    var hex: String {
        let c = rgb
        return String(format: "#%02X%02X%02X", c.r, c.g, c.b)
    }

    /// WCAG 相対輝度
    var luminance: Double {
        let c = rgb
        func channel(_ v: Int) -> Double {
            let x = Double(v) / 255
            return x <= 0.03928 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(c.r) + 0.7152 * channel(c.g) + 0.0722 * channel(c.b)
    }

    var textColor: Color { luminance > 0.45 ? .black : .white }

    func contrast(with other: HSB) -> Double {
        let l1 = max(luminance, other.luminance), l2 = min(luminance, other.luminance)
        return (l1 + 0.05) / (l2 + 0.05)
    }

    static func fromHex(_ text: String) -> HSB? {
        var s = text.trimmingCharacters(in: .whitespaces).uppercased()
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        let r = Double((v >> 16) & 0xFF) / 255, g = Double((v >> 8) & 0xFF) / 255, b = Double(v & 0xFF) / 255
        return HSB(Color(red: r, green: g, blue: b))
    }
}

enum Harmony: String, CaseIterable, Identifiable {
    case complementary = "補色"
    case analogous = "類似色"
    case triadic = "トライアド"
    case split = "スプリット補色"
    case tetradic = "テトラード"
    case monochrome = "モノクロマティック"
    case shades = "グラデーション"
    var id: String { rawValue }

    func colors(from base: HSB) -> [HSB] {
        switch self {
        case .complementary:
            [base, HSB(h: base.h + 0.5, s: base.s, b: base.b)]
        case .analogous:
            [-2, -1, 0, 1, 2].map { HSB(h: base.h + Double($0) / 12, s: base.s, b: base.b) }
        case .triadic:
            [0, 1, 2].map { HSB(h: base.h + Double($0) / 3, s: base.s, b: base.b) }
        case .split:
            [base, HSB(h: base.h + 5.0 / 12, s: base.s, b: base.b), HSB(h: base.h + 7.0 / 12, s: base.s, b: base.b)]
        case .tetradic:
            [0, 1, 2, 3].map { HSB(h: base.h + Double($0) / 4, s: base.s, b: base.b) }
        case .monochrome:
            [0.25, 0.45, 0.65, 0.85, 1.0].map { HSB(h: base.h, s: base.s * $0, b: min(1, base.b * (1.4 - $0 * 0.4))) }
        case .shades:
            (0..<6).map { HSB(h: base.h, s: base.s, b: 1 - Double($0) * 0.15) }
        }
    }
}

struct Palette: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var colors: [HSB]
}
