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

enum HotkeyTarget: String, CaseIterable {
    case clipboard
    case colorPicker

    var hotKeyID: UInt32 {
        switch self {
        case .clipboard: return 1
        case .colorPicker: return 2
        }
    }

    var defaultShortcut: HotkeyShortcut {
        switch self {
        case .clipboard:
            // Ctrl + Cmd + V
            return HotkeyShortcut(
                keyCode: UInt32(kVK_ANSI_V),
                carbonModifiers: UInt32(cmdKey | controlKey),
                cocoaModifiers: [.command, .control]
            )
        case .colorPicker:
            // Ctrl + Cmd + C
            return HotkeyShortcut(
                keyCode: UInt32(kVK_ANSI_C),
                carbonModifiers: UInt32(cmdKey | controlKey),
                cocoaModifiers: [.command, .control]
            )
        }
    }

    var hasCustomKey: String { "hasCustomHotkey_\(rawValue)" }
    var keyCodeKey: String { "customHotkeyKeyCode_\(rawValue)" }
    var modifiersKey: String { "customHotkeyModifiers_\(rawValue)" }
}

struct HotkeyShortcut: Equatable {
    let keyCode: UInt32
    let carbonModifiers: UInt32
    let cocoaModifiers: NSEvent.ModifierFlags

    static let `default` = HotkeyTarget.clipboard.defaultShortcut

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

    @Published var shortcut: HotkeyShortcut
    @Published var colorPickerShortcut: HotkeyShortcut

    var onColorPickerHotkeyPressed: (() -> Void)?

    private var hotKeyRefs: [HotkeyTarget: EventHotKeyRef] = [:]
    private var eventHandlerInstalled = false
    private let signature: OSType = 0x434C5042 // 'CLPB'

    var isDefault: Bool { isDefault(for: .clipboard) }

    func isDefault(for target: HotkeyTarget) -> Bool {
        shortcut(for: target) == target.defaultShortcut
    }

    func shortcut(for target: HotkeyTarget) -> HotkeyShortcut {
        switch target {
        case .clipboard: return shortcut
        case .colorPicker: return colorPickerShortcut
        }
    }

    private init() {
        self.shortcut = Self.loadShortcut(for: .clipboard)
        self.colorPickerShortcut = Self.loadShortcut(for: .colorPicker)
    }

    private static func loadShortcut(for target: HotkeyTarget) -> HotkeyShortcut {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: target.hasCustomKey) {
            let savedCode = UInt32(defaults.integer(forKey: target.keyCodeKey))
            let savedMods = UInt32(defaults.integer(forKey: target.modifiersKey))
            return HotkeyShortcut(
                keyCode: savedCode,
                carbonModifiers: savedMods,
                cocoaModifiers: cocoaModifiers(fromCarbon: savedMods)
            )
        }
        return target.defaultShortcut
    }

    func registerHotkey() {
        installHandlerIfNeeded()
        for target in HotkeyTarget.allCases {
            register(target: target)
        }
        NotificationCenter.default.post(name: .hotkeyDidChange, object: nil)
    }

    private func register(target: HotkeyTarget) {
        if let existing = hotKeyRefs[target] {
            UnregisterEventHotKey(existing)
            hotKeyRefs.removeValue(forKey: target)
        }

        let current = shortcut(for: target)
        var hotKeyID = EventHotKeyID()
        hotKeyID.signature = signature
        hotKeyID.id = target.hotKeyID

        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            current.keyCode,
            current.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if status == noErr, let ref {
            hotKeyRefs[target] = ref
        }
    }

    func updateShortcut(for target: HotkeyTarget = .clipboard, keyCode: UInt16, cocoaFlags: NSEvent.ModifierFlags) {
        let filtered = cocoaFlags.intersection([.command, .control, .option, .shift])
        let carbonMods = Self.carbonModifiers(fromCocoa: filtered)
        let updated = HotkeyShortcut(
            keyCode: UInt32(keyCode),
            carbonModifiers: carbonMods,
            cocoaModifiers: filtered
        )

        switch target {
        case .clipboard: shortcut = updated
        case .colorPicker: colorPickerShortcut = updated
        }

        let defaults = UserDefaults.standard
        defaults.set(true, forKey: target.hasCustomKey)
        defaults.set(Int(updated.keyCode), forKey: target.keyCodeKey)
        defaults.set(Int(updated.carbonModifiers), forKey: target.modifiersKey)

        registerHotkey()
    }

    func resetToDefault(for target: HotkeyTarget = .clipboard) {
        switch target {
        case .clipboard: shortcut = target.defaultShortcut
        case .colorPicker: colorPickerShortcut = target.defaultShortcut
        }

        let defaults = UserDefaults.standard
        defaults.set(false, forKey: target.hasCustomKey)
        defaults.removeObject(forKey: target.keyCodeKey)
        defaults.removeObject(forKey: target.modifiersKey)

        registerHotkey()
    }

    private func installHandlerIfNeeded() {
        guard !eventHandlerInstalled else { return }
        eventHandlerInstalled = true

        var eventType = EventTypeSpec()
        eventType.eventClass = OSType(kEventClassKeyboard)
        eventType.eventKind = OSType(kEventHotKeyPressed)

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        InstallEventHandler(GetApplicationEventTarget(), { (_, event, userData) -> OSStatus in
            guard let event, let userData else { return noErr }
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr else { return noErr }

            let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async {
                if hotKeyID.id == HotkeyTarget.colorPicker.hotKeyID {
                    if let handler = manager.onColorPickerHotkeyPressed {
                        handler()
                    } else {
                        PopupPanelController.shared.togglePopup(tab: .colorPicker)
                    }
                } else {
                    PopupPanelController.shared.togglePopup(tab: .clipboard)
                }
            }
            return noErr
        }, 1, &eventType, selfPtr, nil)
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
