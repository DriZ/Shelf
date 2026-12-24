//
//  SettingsView.swift
//  Shelf
//
//  Created by driz on 09.12.2026.
//

import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @ObservedObject var manager = ClipboardManager.shared
    @ObservedObject var lang = LanguageManager.shared
    @ObservedObject var updater = UpdateManager.shared
    
    @State private var launchAtLogin: Bool = SMAppService.mainApp.status == .enabled
    @AppStorage("syntaxHighlightingEnabled") private var syntaxHighlightingEnabled: Bool = true
    
    var body: some View {
        Form {
            Section {
                // Язык
                Picker(lang.localized("lang_title"), selection: $lang.selectedLanguage) {
                    Text(lang.localized("lang_system")).tag(AppLanguage.system.rawValue)
                    Text(lang.localized("lang_en")).tag(AppLanguage.en.rawValue)
                    Text(lang.localized("lang_ru")).tag(AppLanguage.ru.rawValue)
                    Text(lang.localized("lang_uk")).tag(AppLanguage.uk.rawValue)
                }
                
                // Размер буфера
                HStack {
                    Text(lang.localized("history_size"))
                    Spacer()
                    TextField(value: $manager.maxHistorySize, format: .number) {
                        EmptyView()
                    }
                    .multilineTextAlignment(.trailing)
                    .frame(width: 64)
                    .textFieldStyle(.roundedBorder)

                    Stepper(value: $manager.maxHistorySize, in: 5...500, step: 5) {
                        EmptyView()
                    }
                    .labelsHidden()
                }
                
                // Настройки кейбинда
                HStack {
                    Text(lang.localized("shortcut_label"))
                    Spacer()
                    ShortcutRecorderView(target: .clipboard)
                }

                HStack {
                    Text(lang.localized("shortcut_label_picker"))
                    Spacer()
                    ShortcutRecorderView(target: .colorPicker)
                }
                
                // Запускать при старте
                Toggle(lang.localized("launch_at_login"), isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { newValue in
                        setLaunchAtLogin(enabled: newValue)
                    }
            }
            
            Section(header: Text(lang.localized("save_types"))) {
                Toggle(lang.localized("type_text"), isOn: $manager.saveText)
                Toggle(lang.localized("syntax_highlighting"), isOn: $syntaxHighlightingEnabled)
                Toggle(lang.localized("type_images"), isOn: $manager.saveImages)
                Toggle(lang.localized("type_files"), isOn: $manager.saveFiles)
            }
            
            Section {
                Toggle(lang.localized("clear_on_quit"), isOn: $manager.clearOnQuit)
                
                Button(role: .destructive) {
                    manager.clearHistory(keepPinned: false)
                } label: {
                    Text(lang.localized("clear_history"))
                }
            }
            
            Section(lang.localized("about_title")) {
                HStack {
                    Text(lang.localized("about_author"))
                    Spacer()
                    Text("DriZ")
                        .foregroundColor(.secondary)
                }

                HStack {
                    Text(lang.localized("about_version"))
                    Spacer()
                    Text(appVersionString)
                        .foregroundColor(.secondary)
                }

                HStack {
                    Text(lang.localized("app_site"))
                    Spacer()
                    Link("GitHub", destination: URL(string: "https://github.com/DriZ/Shelf")!)
                }
                
                Toggle(lang.localized("check_for_updates_toggle"), isOn: $updater.checkForUpdatesEnabled)
                    .onChange(of: updater.checkForUpdatesEnabled) { enabled in
                        if !enabled {
                            updater.autoUpdateEnabled = false
                            updater.availableUpdate = nil
                        }
                    }

                Toggle(lang.localized("auto_update"), isOn: $updater.autoUpdateEnabled)
                    .disabled(!updater.checkForUpdatesEnabled)

                HStack {
                    Button(lang.localized("check_updates")) {
                        updater.checkForUpdates(silent: false, allowLaunchAlert: false)
                    }
                    .disabled(!updater.checkForUpdatesEnabled)

                    if updater.checkForUpdatesEnabled, let update = updater.availableUpdate {
                        Button(String(format: lang.localized("install_version"), update.version)) {
                            updater.installAvailableUpdate()
                        }
                        .buttonStyle(.borderedProminent)
                    }

                    if !updater.statusMessage.isEmpty {
                        Text(updater.statusMessage)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 440, height: 450)
        .onAppear {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
    
    private var appVersionString: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "v\(version) (\(build))"
    }
    
    func setLaunchAtLogin(enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}
