//
//  AppDelegate.swift
//  Shelf
//
//  Created by driz on 09.12.2026.
//

import SwiftUI
import AppKit
import ServiceManagement
import Combine

@main
struct ClipboardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings {
            SettingsView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var updateAlertCancellable: Any?
    private var isShowingUpdateAlert = false
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Инициализация мониторинга буфера
        _ = ClipboardManager.shared
        
        // Настройка иконки в Menu Bar
        setupStatusBar()
        
        // Регистрация глобального хоткея Cmd+Ctrl+V
        HotkeyAndPasteHelper.shared.onHotkeyPressed = {
            DispatchQueue.main.async {
                PopupPanelController.shared.togglePopup(tab: .clipboard)
            }
        }
        HotkeyAndPasteHelper.shared.registerGlobalHotkey()
        
        // Запрос на автозапуск при первом старте
        handleFirstLaunchPrompt()
        
        // Тихая проверка обновлений с GitHub при старте
        UpdateManager.shared.checkOnLaunchIfNeeded()
        
        updateAlertCancellable = UpdateManager.shared.$launchAlertUpdate
            .receive(on: DispatchQueue.main)
            .compactMap { $0 }
            .sink { [weak self] update in
                self?.presentLaunchUpdateAlert(update)
            }
    }
    
    private func presentLaunchUpdateAlert(_ update: AvailableUpdate) {
        guard !isShowingUpdateAlert else { return }
        isShowingUpdateAlert = true
        defer {
            isShowingUpdateAlert = false
            UpdateManager.shared.dismissLaunchAlert()
        }

        let lang = LanguageManager.shared
        let alert = NSAlert()
        alert.messageText = String(format: lang.localized("update_available"), update.version)
        alert.informativeText = lang.localized("update_alert_message")
        alert.addButton(withTitle: lang.localized("update_now"))
        alert.addButton(withTitle: lang.localized("later"))

        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            UpdateManager.shared.installAvailableUpdate()
        }
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        if ClipboardManager.shared.clearOnQuit {
            ClipboardManager.shared.clearHistory(keepPinned: false)
        }
    }
    
    private func setupStatusBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "clipboard", accessibilityDescription: "Clipboard")
        }
        rebuildMenu()
        
        // Обновляем меню при смене языка
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.rebuildMenu()
        }
        
        NotificationCenter.default.addObserver(forName: .hotkeyDidChange, object: nil, queue: .main) { [weak self] _ in
            self?.rebuildMenu()
        }
    }
    
    private func rebuildMenu() {
        let menu = NSMenu()
        let lang = LanguageManager.shared

        let shortcutLabel = HotkeyManager.shared.shortcut.displayString
        let openItem = NSMenuItem(
            title: "Clipboard (\(shortcutLabel))",
            action: #selector(openPopupFromMenu),
            keyEquivalent: ""
        )
        menu.addItem(openItem)
        menu.addItem(NSMenuItem.separator())

        let clearItem = NSMenuItem(title: lang.localized("clear_history"), action: #selector(clearHistoryAction), keyEquivalent: "")
        menu.addItem(clearItem)

        let settingsItem = NSMenuItem(title: lang.localized("settings"), action: #selector(openSettings), keyEquivalent: ",")
        menu.addItem(settingsItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: lang.localized("quit"), action: #selector(quitApp), keyEquivalent: "q")
        menu.addItem(quitItem)

        statusItem?.menu = menu
    }
    
    @objc private func openPopupFromMenu() {
        PopupPanelController.shared.showPopup()
    }
    
    @objc private func clearHistoryAction() {
        ClipboardManager.shared.clearHistory(keepPinned: false)
    }
    
    @objc private func openSettings() {
        let title = LanguageManager.shared.localized("settings")
        
        if settingsWindow == nil {
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 440, height: 390),
                styleMask: [.titled, .closable],
                backing: .buffered,
                defer: false
            )
            window.center()
            window.title = title
            window.contentView = NSHostingView(rootView: SettingsView())
            window.isReleasedWhenClosed = false
            settingsWindow = window
        }
        settingsWindow?.title = title
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
    
    private func handleFirstLaunchPrompt() {
        let hasAskedKey = "hasAskedLaunchAtLogin"
        guard !UserDefaults.standard.bool(forKey: hasAskedKey) else { return }
        UserDefaults.standard.set(true, forKey: hasAskedKey)
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            let lang = LanguageManager.shared
            let alert = NSAlert()
            alert.messageText = lang.localized("launch_prompt_title")
            alert.informativeText = lang.localized("launch_prompt_msg")
            alert.addButton(withTitle: lang.localized("yes"))
            alert.addButton(withTitle: lang.localized("no"))
            
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() == .alertFirstButtonReturn {
                try? SMAppService.mainApp.register()
            }
        }
    }
}
