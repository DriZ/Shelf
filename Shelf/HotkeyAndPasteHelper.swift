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
    
    // Проверка и запрос прав Accessibility
    func checkAccessibility(prompt: Bool = false) -> Bool {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }
    
    // Получение координат текстового курсора (или курсора мыши как fallback)
    func getCursorLocation() -> NSPoint {
        if AXIsProcessTrusted() {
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
                            // Конвертируем координаты из AX (сверху-слева) в Cocoa (снизу-слева)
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
