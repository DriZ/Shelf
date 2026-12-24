//
//  ColorPickerTabView.swift
//  Shelf
//
//  Created by driz on 23.12.2026.
//

import Foundation
import SwiftUI

struct SidebarTabRail: View {
    @Binding var selectedTab: ShelfTab

    var body: some View {
        VStack(spacing: 8) {
            railButton(tab: .clipboard, icon: "doc.on.clipboard", helpKey: "tab_clipboard")
            railButton(tab: .colorPicker, icon: "eyedropper", helpKey: "tab_color_picker")
            Spacer(minLength: 0)
        }
        .padding(.vertical, 4)
        .frame(width: 40)
    }

    private func railButton(tab: ShelfTab, icon: String, helpKey: LocalizedStringKey) -> some View {
        let active = selectedTab == tab
        return Button {
            selectedTab = tab
        } label: {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(active ? .white : .secondary)
                .frame(width: 36, height: 36)
                .background(active ? Color.accentColor : Color.primary.opacity(0.08))
                .background(.ultraThickMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(
                            active ? Color.accentColor.opacity(0.6) : Color.primary.opacity(0.15),
                            lineWidth: 1
                        )
                )
        }
        .buttonStyle(.plain)
        .help(Text(helpKey))
    }
}

private struct HueSliderBar: View {
    @Binding var hue: Double
    var onChange: ((Double) -> Void)? = nil

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let clamped = min(max(hue, 0), 1)
            let knobSize: CGFloat = 14
            let knobX = clamped * (width - knobSize)

            ZStack(alignment: .leading) {
                LinearGradient(
                    colors: (0...12).map { i in
                        Color(hue: Double(i) / 12.0, saturation: 0.9, brightness: 0.95)
                    },
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(height: 12)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Color.primary.opacity(0.18), lineWidth: 1)
                )

                Circle()
                    .fill(Color(hue: clamped, saturation: 0.9, brightness: 0.95))
                    .frame(width: knobSize, height: knobSize)
                    .overlay(Circle().stroke(Color.white, lineWidth: 2))
                    .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                    .offset(x: knobX)
            }
            .frame(height: knobSize)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let newHue = min(max(value.location.x / width, 0), 1)
                        hue = newHue
                        onChange?(newHue)
                    }
            )
        }
        .frame(height: 14)
    }
}

struct ColorPickerContrastPreviewView: View {
    @ObservedObject var store: ColorPickerStore
    @State private var mode: PreviewMode = .palette
    @State private var hue: Double = 0.52

    enum PreviewMode { case contrast, palette }

    private let baseHues: [Double] = [
        0.0, 0.04, 0.08, 0.13, 0.16, 0.25, 0.38, 0.48, 0.54, 0.60, 0.68, 0.77, 0.88, 0.94
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("", selection: $mode) {
                Text(LocalizedStringKey("color_preview_contrast")).tag(PreviewMode.contrast)
                Text(LocalizedStringKey("color_preview_palette")).tag(PreviewMode.palette)
            }
            .pickerStyle(.segmented)

            if mode == .contrast {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(store.color)
                    .frame(height: 150)
                    .overlay(
                        VStack(spacing: 8) {
                            Text("Aa - White")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.white)
                            Text("Aa - Black")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.black)
                        }
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                    )
            } else {
                // Слайдер оттенка (Hue)
                HueSliderBar(hue: $hue)
                .frame(height: 12)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    Slider(value: $hue, in: 0...1)
                        .opacity(0.015) // кликабельный/перетаскиваемый трек поверх градиента
                )

                // Сетка 8x5 = 40 оттенков текущего Hue
                let rows = 5
                let cols = 8
                VStack(spacing: 4) {
                    ForEach(0..<rows, id: \.self) { row in
                        HStack(spacing: 4) {
                            ForEach(0..<cols, id: \.self) { col in
                                let sat = Double(col + 1) / Double(cols)
                                let bright = 1.0 - (Double(row) * 0.16)
                                let ns = NSColor(calibratedHue: hue, saturation: sat, brightness: bright, alpha: 1)
                                    .usingColorSpace(.sRGB) ?? .white

                                Button {
                                    store.apply(nsColor: ns, recordHistory: true)
                                } label: {
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(Color(nsColor: ns))
                                        .frame(height: 24)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                // Быстрый ряд базовых оттенков + шкала серого
                HStack(spacing: 4) {
                    ForEach(baseHues, id: \.self) { h in
                        let ns = NSColor(calibratedHue: h, saturation: 0.8, brightness: 0.9, alpha: 1)
                            .usingColorSpace(.sRGB) ?? .white
                        Button {
                            hue = h
                            store.apply(nsColor: ns, recordHistory: true)
                        } label: {
                            Circle()
                                .fill(Color(nsColor: ns))
                                .frame(height: 16)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 2)

                HStack(spacing: 4) {
                    ForEach(0..<8, id: \.self) { i in
                        let v = Double(i) / 7.0
                        let ns = NSColor(calibratedWhite: v, alpha: 1).usingColorSpace(.sRGB) ?? .white
                        Button {
                            store.apply(nsColor: ns, recordHistory: true)
                        } label: {
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(Color(nsColor: ns))
                                .frame(height: 14)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(12)
    }
}

struct ColorPickerPanelView: View {
    @ObservedObject var store: ColorPickerStore
    @State private var draftValues: [String: String] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button {
                    store.pickFromScreen()
                } label: {
                    Label(LocalizedStringKey("color_picker_eyedropper"), systemImage: "eyedropper.halffull")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Spacer()
            }

            if store.inputError != nil {
                Text(LocalizedStringKey("color_picker_invalid_format"))
                    .font(.system(size: 11))
                    .foregroundColor(.red)
            }

            VStack(spacing: 5) {
                ForEach(store.formats) { item in
                    let isEditable = item.id != "swiftui"
                    HStack(spacing: 8) {
                        Text(item.title)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                            .frame(width: 52, alignment: .leading)

                        if isEditable {
                            TextField(
                                text: Binding(
                                    get: { draftValues[item.id] ?? item.value },
                                    set: { newVal in
                                        draftValues[item.id] = newVal
                                        store.update(value: newVal, forFormatID: item.id)
                                    }
                                )
                            ) { EmptyView() }
                            .textFieldStyle(.plain)
                            .font(.system(size: 11.5, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            Text(item.value)
                                .font(.system(size: 11.5, design: .monospaced))
                                .lineLimit(1)
                                .truncationMode(.tail)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Button {
                            store.copy(item.value)
                        } label: {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 11))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color.primary.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
            }
            .onChange(of: store.inputText) { _ in
                draftValues.removeAll()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(LocalizedStringKey("color_picker_history"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 6) {
                    ForEach(store.recentHexes, id: \.self) { hex in
                        Button {
                            if let ns = ColorPickerStore.parseColor(from: hex) {
                                store.apply(nsColor: ns, recordHistory: false)
                                store.copy(hex, recordColor: false)
                            }
                        } label: {
                            VStack(spacing: 2) {
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(Color(nsColor: ColorPickerStore.parseColor(from: hex) ?? .clear))
                                    .frame(height: 22)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                                            .stroke(Color.primary.opacity(0.2), lineWidth: 1)
                                    )
                                Text(hex)
                                    .font(.system(size: 8.5, design: .monospaced))
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(12)
    }
}
