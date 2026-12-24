//
//  ColorPickerStore.swift
//  Shelf
//
//  Created by driz on 23.12.2026.
//

import SwiftUI
import AppKit
import Combine

enum ShelfTab: String, CaseIterable {
    case clipboard
    case colorPicker
}

struct ColorFormatOutput: Identifiable {
    let id: String
    let title: String
    let value: String
}

@MainActor
final class ColorPickerStore: ObservableObject {
    @Published var color: Color = Color(red: 0.22, green: 0.74, blue: 0.97)
    @Published var inputText: String = "#38BDF8"
    @Published var inputError: String? = nil
    @Published var recentHexes: [String] = []

    private let storageKey = "shelf.colorPicker.recentHexes"
    private var sampler: NSColorSampler?

    init() {
        loadRecents()
        if let first = recentHexes.first, let nsColor = Self.parseColor(from: first) {
            color = Color(nsColor: nsColor)
            inputText = first
        }
    }

    var nsColor: NSColor {
        NSColor(color).usingColorSpace(.sRGB) ?? NSColor(color)
    }

    var formats: [ColorFormatOutput] {
        let c = nsColor
        let r = Int(round(c.redComponent * 255))
        let g = Int(round(c.greenComponent * 255))
        let b = Int(round(c.blueComponent * 255))
        let a = c.alphaComponent

        let hex = String(format: "#%02X%02X%02X", r, g, b)
        let rgba = a < 0.999
            ? String(format: "rgba(%d, %d, %d, %.2f)", r, g, b, a)
            : "rgb(\(r), \(g), \(b))"

        var h: CGFloat = 0, s: CGFloat = 0, brightness: CGFloat = 0
        let hsbSource = NSColor(color).usingColorSpace(.deviceRGB) ?? c
        hsbSource.getHue(&h, saturation: &s, brightness: &brightness, alpha: nil)

        let lightness = brightness * (1 - s / 2)
        let satHSL: CGFloat
        if lightness == 0 || lightness == 1 {
            satHSL = 0
        } else {
            satHSL = (brightness - lightness) / min(lightness, 1 - lightness)
        }

        let hsl = "hsl(\(Int(round(h * 360))), \(Int(round(satHSL * 100))), \(Int(round(lightness * 100)))%)"
        let hsb = "hsb(\(Int(round(h * 360))), \(Int(round(s * 100))), \(Int(round(brightness * 100)))%)"

        let swiftUIColor = String(
            format: "Color(red: %.3f, green: %.3f, blue: %.3f)",
            c.redComponent, c.greenComponent, c.blueComponent
        )
        let nsColorCode = String(
            format: "NSColor(srgbRed: %.3f, green: %.3f, blue: %.3f, alpha: %.2f)",
            c.redComponent, c.greenComponent, c.blueComponent, a
        )
        let cssVar = "--color: \(hex.lowercased());"

        return [
            .init(id: "hex", title: "HEX", value: hex),
            .init(id: "rgb", title: "RGB", value: rgba),
            .init(id: "hsl", title: "HSL", value: hsl),
            .init(id: "hsb", title: "HSB", value: hsb),
            .init(id: "swiftui", title: "SwiftUI", value: swiftUIColor),
            .init(id: "nscolor", title: "NSColor", value: nsColorCode),
            .init(id: "css", title: "CSS var", value: cssVar)
        ]
    }

    func pickFromScreen() {
        let sampler = NSColorSampler()
        self.sampler = sampler
        sampler.show { [weak self] selected in
            let selectedColor = selected
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let selectedColor {
                    self.apply(nsColor: selectedColor, recordHistory: true)
                }
                self.sampler = nil
            }
        }
    }

    func apply(nsColor: NSColor, recordHistory: Bool) {
        let srgb = nsColor.usingColorSpace(.sRGB) ?? nsColor
        color = Color(nsColor: srgb)
        let hex = Self.hexString(from: srgb)
        inputText = hex
        inputError = nil
        if recordHistory {
            pushRecent(hex: hex)
        }
    }

    func applyManualInput() {
        guard let parsed = Self.parseColor(from: inputText) else {
            inputError = "Неверный формат (поддерживаются HEX, RGB, HSL)"
            return
        }
        apply(nsColor: parsed, recordHistory: true)
    }

    func copy(_ value: String, recordColor: Bool = true) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(value, forType: .string)
        if recordColor {
            pushRecent(hex: Self.hexString(from: nsColor))
        }
    }
    
    func update(value: String, forFormatID id: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        switch id {
        case "hex", "rgb":
            if let parsed = Self.parseColor(from: trimmed) {
                apply(nsColor: parsed, recordHistory: false)
                inputError = nil
            } else {
                inputError = "invalid_color_format"
            }
        case "hsl":
            if let parsed = Self.parseHSL(from: trimmed) {
                apply(nsColor: parsed, recordHistory: false)
                inputError = nil
            } else {
                inputError = "invalid_color_format"
            }
        default:
            break
        }
    }
    
    static func parseHSL(from raw: String) -> NSColor? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard s.hasPrefix("hsl("), s.hasSuffix(")") else { return nil }
        let parts = s.dropFirst(4).dropLast().split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 3,
              let hDeg = Double(parts[0]),
              let sPct = Double(parts[1].replacingOccurrences(of: "%", with: "")),
              let lPct = Double(parts[2].replacingOccurrences(of: "%", with: "")) else { return nil }

        let h = ((hDeg.truncatingRemainder(dividingBy: 360)) + 360).truncatingRemainder(dividingBy: 360) / 360
        let sat = max(0, min(1, sPct / 100))
        let light = max(0, min(1, lPct / 100))

        let c = (1 - abs(2 * light - 1)) * sat
        let x = c * (1 - abs((h * 6).truncatingRemainder(dividingBy: 2) - 1))
        let m = light - c / 2

        let (r1, g1, b1): (Double, Double, Double)
        switch h * 6 {
        case 0..<1: (r1, g1, b1) = (c, x, 0)
        case 1..<2: (r1, g1, b1) = (x, c, 0)
        case 2..<3: (r1, g1, b1) = (0, c, x)
        case 3..<4: (r1, g1, b1) = (0, x, c)
        case 4..<5: (r1, g1, b1) = (x, 0, c)
        default:    (r1, g1, b1) = (c, 0, x)
        }

        return NSColor(srgbRed: r1 + m, green: g1 + m, blue: b1 + m, alpha: 1)
    }

    private func pushRecent(hex: String) {
        var updated = recentHexes.filter { $0.caseInsensitiveCompare(hex) != .orderedSame }
        updated.insert(hex.uppercased(), at: 0)
        recentHexes = Array(updated.prefix(10))
        UserDefaults.standard.set(recentHexes, forKey: storageKey)
    }

    private func loadRecents() {
        recentHexes = UserDefaults.standard.stringArray(forKey: storageKey) ?? []
    }

    static func hexString(from color: NSColor) -> String {
        let c = color.usingColorSpace(.sRGB) ?? color
        let r = Int(round(c.redComponent * 255))
        let g = Int(round(c.greenComponent * 255))
        let b = Int(round(c.blueComponent * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    static func parseColor(from raw: String) -> NSColor? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        // HEX: #rgb, #rrggbb, #rrggbbaa
        var hex = s.hasPrefix("#") ? String(s.dropFirst()) : s
        if hex.range(of: "^[0-9a-f]{3}$", options: .regularExpression) != nil {
            hex = hex.map { "\($0)\($0)" }.joined()
        }
        if hex.range(of: "^[0-9a-f]{6}([0-9a-f]{2})?$", options: .regularExpression) != nil,
           let value = UInt64(hex, radix: 16) {
            if hex.count == 6 {
                let r = CGFloat((value >> 16) & 0xFF) / 255
                let g = CGFloat((value >> 8) & 0xFF) / 255
                let b = CGFloat(value & 0xFF) / 255
                return NSColor(srgbRed: r, green: g, blue: b, alpha: 1)
            } else {
                let r = CGFloat((value >> 24) & 0xFF) / 255
                let g = CGFloat((value >> 16) & 0xFF) / 255
                let b = CGFloat((value >> 8) & 0xFF) / 255
                let a = CGFloat(value & 0xFF) / 255
                return NSColor(srgbRed: r, green: g, blue: b, alpha: a)
            }
        }

        // rgb(r, g, b)
        if s.hasPrefix("rgb("), s.hasSuffix(")") {
            let parts = s.dropFirst(4).dropLast().split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            if parts.count == 3,
               let r = Double(parts[0]), let g = Double(parts[1]), let b = Double(parts[2]) {
                return NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: 1)
            }
        }

        return nil
    }
}
