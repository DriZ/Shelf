//
//  ShortcutRecorderView.swift
//  Shelf
//
//  Created by driz on 09.12.2026.
//

import SwiftUI
import Combine
import ServiceManagement

struct ShortcutRecorderView: View {
    @ObservedObject var hotkeyManager = HotkeyManager.shared
    @ObservedObject var lang = LanguageManager.shared
    @State private var isRecording = false
    @State private var monitor: Any?
    
    var body: some View {
        HStack(spacing: 8) {
            Button {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            } label: {
                Text(isRecording ? "..." : hotkeyManager.shortcut.displayString)
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .frame(minWidth: 76)
                    .padding(.vertical, 3)
                    .padding(.horizontal, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(isRecording ? .orange : .accentColor)
            
            Button(lang.localized("reset_shortcut")) {
                stopRecording()
                hotkeyManager.resetToDefault()
            }
            .fixedSize(horizontal: true, vertical: false)
            .disabled(hotkeyManager.isDefault && !isRecording)
        }
        .onDisappear {
            stopRecording()
        }
    }
    
    private func startRecording() {
        stopRecording()
        isRecording = true
        
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Esc отменяет запись
            if event.keyCode == 53 {
                stopRecording()
                return nil
            }
            
            let mods = event.modifierFlags.intersection([.command, .control, .option, .shift])
            // Требуем хотя бы один модификатор
            guard !mods.isEmpty else {
                return nil
            }
            
            HotkeyManager.shared.updateShortcut(keyCode: event.keyCode, cocoaFlags: mods)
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
