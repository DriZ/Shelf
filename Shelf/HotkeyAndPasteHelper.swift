//
//  HotkeyAndPasteHelper.swift
//  Shelf
//
//  Created by driz on 09.12.2026.
//

import Foundation
import AppKit
import Carbon

final class HotkeyAndPasteHelper {
    static let shared = HotkeyAndPasteHelper()
    
    var onHotkeyPressed: (() -> Void)?
    private var hotKeyRef: EventHotKeyRef?
    
    private init() {}
    
    func registerGlobalHotkey() {
        HotkeyManager.shared.registerHotkey()
    }
    
    // Проверка и при необходимости системный запрос прав Accessibility
    func checkAccessibility(prompt: Bool = false) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    // Вызов вставки: запрашивает права только если их нет в момент вставки
    func pasteSelectedItem() {
        guard checkAccessibility(prompt: false) else {
            promptAccessibilityIfNeeded()
            return
        }
        simulatePaste()
    }

    private func promptAccessibilityIfNeeded() {
        DispatchQueue.main.async {
            let lang = LanguageManager.shared
            let alert = NSAlert()
            alert.messageText = lang.localized("accessibility_title")
            alert.informativeText = lang.localized("accessibility_msg")
            alert.addButton(withTitle: lang.localized("open_settings"))
            alert.addButton(withTitle: lang.localized("no"))

            NSApp.activate(ignoringOtherApps: true)
            let response = alert.runModal()

            if response == .alertFirstButtonReturn {
                _ = self.checkAccessibility(prompt: true)
                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
    
    // Получение координат текстового курсора (или курсора мыши как fallback)
    func getCursorLocation() -> NSPoint {
        if checkAccessibility(prompt: false) {
            let systemWide = AXUIElementCreateSystemWide()
            var focusedElement: CFTypeRef?
            if AXUIElementCopyAttributeValue(systemWide, kAXFocusedUIElementAttribute as CFString, &focusedElement) == .success,
               let element = focusedElement {
                
                var selectedRangeValue: CFTypeRef?
                if AXUIElementCopyAttributeValue(element as! AXUIElement, kAXSelectedTextRangeAttribute as CFString, &selectedRangeValue) == .success,
                   let rangeVal = selectedRangeValue {
                    
                    var boundsValue: CFTypeRef?
                    if AXUIElementCopyParameterizedAttributeValue(element as! AXUIElement, kAXBoundsForRangeParameterizedAttribute as CFString, rangeVal, &boundsValue) == .success,
                       let bVal = boundsValue {
                        
                        var rect = CGRect.zero
                        if AXValueGetValue(bVal as! AXValue, .cgRect, &rect), rect != .zero {
                            if let primaryScreen = NSScreen.screens.first {
                                let screenHeight = primaryScreen.frame.height
                                let cocoaY = screenHeight - rect.maxY
                                return NSPoint(x: rect.minX, y: cocoaY)
                            }
                        }
                    }
                }
            }
        }
        return NSEvent.mouseLocation
    }
    
    // Эмуляция нажатия Cmd + V
    func simulatePaste() {
        let source = CGEventSource(stateID: .hidSystemState)
        let vKeyCode: CGKeyCode = 0x09 // kVK_ANSI_V
        
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: true)
        keyDown?.flags = .maskCommand
        
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: vKeyCode, keyDown: false)
        keyUp?.flags = .maskCommand
        
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }
}
