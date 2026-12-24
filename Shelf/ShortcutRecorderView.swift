//
//  ShortcutRecorderView.swift
//  Shelf
//
//  Created by driz on 09.12.2026.
//

import SwiftUI
import Combine

struct ShortcutRecorderView: View {
    let target: HotkeyTarget

    @ObservedObject var hotkeyManager = HotkeyManager.shared
    @ObservedObject var lang = LanguageManager.shared
    @State private var isRecording = false
    @State private var monitor: Any?

    init(target: HotkeyTarget = .clipboard) {
        self.target = target
    }

    var body: some View {
        let currentShortcut = hotkeyManager.shortcut(for: target)

        HStack(spacing: 8) {
            Button {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            } label: {
                Text(isRecording ? "..." : currentShortcut.displayString)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .frame(minWidth: 76)
                    .padding(.vertical, 3)
                    .padding(.horizontal, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(isRecording ? .orange : .accentColor)

            Button(lang.localized("reset_shortcut")) {
                stopRecording()
                hotkeyManager.resetToDefault(for: target)
            }
            .fixedSize(horizontal: true, vertical: false)
            .disabled(hotkeyManager.isDefault(for: target) && !isRecording)
        }
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording() {
        stopRecording()
        isRecording = true

        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 {
                stopRecording()
                return nil
            }

            let mods = event.modifierFlags.intersection([.command, .control, .option, .shift])
            guard !mods.isEmpty else {
                return nil
            }

            HotkeyManager.shared.updateShortcut(for: target, keyCode: event.keyCode, cocoaFlags: mods)
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        if let currentMonitor = monitor {
            NSEvent.removeMonitor(currentMonitor)
            monitor = nil
        }
    }
}
