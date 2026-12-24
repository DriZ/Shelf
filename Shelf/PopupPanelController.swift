//
//  PopupPanelController.swift
//  Shelf
//
//  Created by driz on 09.12.2026.
//

import Foundation
import AppKit
import SwiftUI

final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class PopupPanelController: NSObject, NSWindowDelegate {
    static let shared = PopupPanelController()
    
    private var panel: KeyablePanel?
    private var previousApp: NSRunningApplication?
    private var eventMonitor: Any?
    private var currentTab: ShelfTab = .clipboard
    
    private override init() {
        super.init()
    }
    
    func togglePopup(tab targetTab: ShelfTab) {
        if let panel, panel.isVisible, currentTab == targetTab {
            hidePopup()
            return
        }

        currentTab = targetTab

        if let panel, panel.isVisible {
            NotificationCenter.default.post(
                name: .popupDidOpen,
                object: nil,
                userInfo: ["tab": targetTab]
            )
            panel.makeKeyAndOrderFront(nil)
        } else {
            showPopup(initialTab: targetTab)
        }
    }
    
    func showPopup(initialTab: ShelfTab = .clipboard) {
        currentTab = initialTab
        previousApp = NSWorkspace.shared.frontmostApplication
        NotificationCenter.default.post(
            name: .popupDidOpen,
            object: nil,
            userInfo: ["tab": initialTab]
        )
        
        if panel == nil {
            createPanel()
        }
        guard let panel = panel else { return }
        
        let cursorPoint = HotkeyAndPasteHelper.shared.getCursorLocation()
        
        let panelWidth: CGFloat = 640
        let panelHeight: CGFloat = 420
        
        var originX = cursorPoint.x
        var originY = cursorPoint.y - panelHeight - 8
        
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(cursorPoint) }) ?? NSScreen.main {
            let frame = screen.visibleFrame
            if originX + panelWidth > frame.maxX {
                originX = frame.maxX - panelWidth - 10
            }
            if originX < frame.minX {
                originX = frame.minX + 10
            }
            if originY < frame.minY {
                originY = cursorPoint.y + 24
            }
        }
        
        panel.setFrame(NSRect(x: originX, y: originY, width: panelWidth, height: panelHeight), display: true)
        panel.makeKeyAndOrderFront(nil)
        
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if self?.handleKeyEvent(event) == true {
                return nil
            }
            return event
        }
    }
    
    func hidePopup() {
        panel?.orderOut(nil)
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
    
    func selectAndPaste(item: ClipboardItem) {
        ClipboardManager.shared.copyToSystemPasteboard(item)
        hidePopup()
        
        // Возвращаем фокус предыдущему приложению и жмем Cmd+V
        previousApp?.activate(options: [.activateIgnoringOtherApps])
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            HotkeyAndPasteHelper.shared.pasteSelectedItem()
        }
    }
    
    private func handleKeyEvent(_ event: NSEvent) -> Bool {
        // Escape закрывает попап
        if event.keyCode == 53 {
            hidePopup()
            return true
        }
        
        if event.modifierFlags.contains(.command), let chars = event.charactersIgnoringModifiers {
            let map: [String: Int] = [
                "1": 0, "2": 1, "3": 2, "4": 3, "5": 4,
                "6": 5, "7": 6, "8": 7, "9": 8, "0": 9
            ]
            if let index = map[chars] {
                let items = ClipboardManager.shared.items
                if index < items.count {
                    selectAndPaste(item: items[index])
                    return true
                }
            }
        }
        return false
    }
    
    private func createPanel() {
        let p = KeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 420),
            styleMask: [.nonactivatingPanel, .borderless],
            backing: .buffered,
            defer: false
        )
        p.level = .floating
        p.backgroundColor = .clear
        p.isOpaque = false
        p.hasShadow = false
        p.delegate = self
        p.contentView = NSHostingView(rootView: PopupView())
        self.panel = p
    }
    
    func windowDidResignKey(_ notification: Notification) {
        hidePopup()
    }
}
