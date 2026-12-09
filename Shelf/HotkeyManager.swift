//
//  HotkeyManager.swift
//  Shelf
//
//  Created by driz on 09.12.2026.
//

import Foundation
import AppKit
import Carbon
import Combine

struct HotkeyShortcut: Equatable {
    let keyCode: UInt32
    let carbonModifiers: UInt32
    let cocoaModifiers: NSEvent.ModifierFlags
    
    // Дефолт: Ctrl + Cmd + V (kVK_ANSI_V = 0x09)
    static let `default` = HotkeyShortcut(
        keyCode: UInt32(kVK_ANSI_V),
        carbonModifiers: UInt32(cmdKey | controlKey),
        cocoaModifiers: [.command, .control]
    )
    
    var displayString: String {
        var parts: [String] = []
        if cocoaModifiers.contains(.control) { parts.append("⌃") }
        if cocoaModifiers.contains(.option) { parts.append("⌥") }
        if cocoaModifiers.contains(.shift) { parts.append("⇧") }
        if cocoaModifiers.contains(.command) { parts.append("⌘") }
        parts.append(keyName(for: keyCode))
        return parts.joined()
    }
    
    private func keyName(for code: UInt32) -> String {
        switch Int(code) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_Space: return "Space"
        case kVK_Return: return "Return"
        case kVK_Tab: return "Tab"
        default: return "Key(\(code))"
        }
    }
}

final class HotkeyManager: ObservableObject {
    static let shared = HotkeyManager()
    
    private let keyCodeStorageKey = "customHotkeyKeyCode"
    private let modifiersStorageKey = "customHotkeyModifiers"
    private let hasCustomStorageKey = "hasCustomHotkey"
    
    @Published var shortcut: HotkeyShortcut
    
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerInstalled = false
    
    var isDefault: Bool {
        shortcut == .default
    }
    
    private init() {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: hasCustomStorageKey) {
            let savedCode = UInt32(defaults.integer(forKey: keyCodeStorageKey))
            let savedMods = UInt32(defaults.integer(forKey: modifiersStorageKey))
            let cocoaMods = Self.cocoaModifiers(fromCarbon: savedMods)
            self.shortcut = HotkeyShortcut(
                keyCode: savedCode,
                carbonModifiers: savedMods,
                cocoaModifiers: cocoaMods
            )
        } else {
            self.shortcut = .default
        }
    }
    
    func registerHotkey() {
        installHandlerIfNeeded()
        
        if let existing = hotKeyRef {
            UnregisterEventHotKey(existing)
            hotKeyRef = nil
        }
        
        var hotKeyID = EventHotKeyID()
        hotKeyID.signature = OSType(0x434C5042) // 'CLPB'
        hotKeyID.id = 1
        
        RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        
        NotificationCenter.default.post(name: .hotkeyDidChange, object: nil)
    }
    
    func updateShortcut(keyCode: UInt16, cocoaFlags: NSEvent.ModifierFlags) {
        let filtered = cocoaFlags.intersection([.command, .control, .option, .shift])
        let carbonMods = Self.carbonModifiers(fromCocoa: filtered)
        
        let updated = HotkeyShortcut(
            keyCode: UInt32(keyCode),
            carbonModifiers: carbonMods,
            cocoaModifiers: filtered
        )
        
        shortcut = updated
        
        let defaults = UserDefaults.standard
        defaults.set(true, forKey: hasCustomStorageKey)
        defaults.set(Int(updated.keyCode), forKey: keyCodeStorageKey)
        defaults.set(Int(updated.carbonModifiers), forKey: modifiersStorageKey)
        
        registerHotkey()
    }
    
    func resetToDefault() {
        shortcut = .default
        
        let defaults = UserDefaults.standard
        defaults.set(false, forKey: hasCustomStorageKey)
        defaults.removeObject(forKey: keyCodeStorageKey)
        defaults.removeObject(forKey: modifiersStorageKey)
        
        registerHotkey()
    }
    
    private func installHandlerIfNeeded() {
        guard !eventHandlerInstalled else { return }
        eventHandlerInstalled = true
        
        var eventType = EventTypeSpec()
        eventType.eventClass = OSType(kEventClassKeyboard)
        eventType.eventKind = OSType(kEventHotKeyPressed)
        
        InstallEventHandler(GetApplicationEventTarget(), { (_, _, _) -> OSStatus in
            HotkeyAndPasteHelper.shared.onHotkeyPressed?()
            return noErr
        }, 1, &eventType, nil, nil)
    }
    
    private static func carbonModifiers(fromCocoa flags: NSEvent.ModifierFlags) -> UInt32 {
        var result: UInt32 = 0
        if flags.contains(.command) { result |= UInt32(cmdKey) }
        if flags.contains(.control) { result |= UInt32(controlKey) }
        if flags.contains(.option) { result |= UInt32(optionKey) }
        if flags.contains(.shift) { result |= UInt32(shiftKey) }
        return result
    }
    
    private static func cocoaModifiers(fromCarbon carbon: UInt32) -> NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if (carbon & UInt32(cmdKey)) != 0 { flags.insert(.command) }
        if (carbon & UInt32(controlKey)) != 0 { flags.insert(.control) }
        if (carbon & UInt32(optionKey)) != 0 { flags.insert(.option) }
        if (carbon & UInt32(shiftKey)) != 0 { flags.insert(.shift) }
        return flags
    }
}

extension Notification.Name {
    static let hotkeyDidChange = Notification.Name("hotkeyDidChange")
}
