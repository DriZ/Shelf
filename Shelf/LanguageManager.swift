//
//  L10n.swift
//  Shelf
//
//  Created by driz on 09.12.2026.
//

import Foundation
import SwiftUI
import Combine

enum AppLanguage: String, CaseIterable, Identifiable {
    case system = "system"
    case en = "en"
    case ru = "ru"
    case uk = "uk"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .system:
            return String(localized: "lang_system")
        case .en:
            return Locale(identifier: "en").localizedString(forLanguageCode: "en")?.capitalized ?? "English"
        case .ru:
            return Locale(identifier: "ru").localizedString(forLanguageCode: "ru")?.capitalized ?? "Русский"
        case .uk:
            return Locale(identifier: "uk").localizedString(forLanguageCode: "uk")?.capitalized ?? "Українська"
        }
    }
}

final class LanguageManager: ObservableObject {
    static let shared = LanguageManager()

    @AppStorage("appLanguage") var selectedLanguage: String = AppLanguage.system.rawValue {
        didSet {
            objectWillChange.send()
            NotificationCenter.default.post(name: .appLanguageDidChange, object: nil)
        }
    }

    var activeLocale: Locale {
        if selectedLanguage == AppLanguage.system.rawValue {
            return .autoupdatingCurrent
        }
        return Locale(identifier: selectedLanguage)
    }

    var activeBundle: Bundle {
        guard selectedLanguage != AppLanguage.system.rawValue,
              let path = Bundle.main.path(forResource: selectedLanguage, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return .main
        }
        return bundle
    }

    func localized(_ key: String) -> String {
        NSLocalizedString(key, tableName: "Localizable", bundle: activeBundle, value: key, comment: "")
    }
}

extension Notification.Name {
    static let appLanguageDidChange = Notification.Name("appLanguageDidChange")
}
