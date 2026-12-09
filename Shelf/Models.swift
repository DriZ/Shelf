//
//  Models.swift
//  Shelf
//
//  Created by driz on 09.12.2026.
//

import Foundation
import AppKit

enum ClipboardItemType: String, Codable {
    case text
    case image
    case file
}

struct ClipboardItem: Identifiable, Codable, Equatable {
    let id: UUID
    let date: Date
    let type: ClipboardItemType
    var isPinned: Bool
    
    // Для текста (в одну строку для превью в списке и полный текст)
    let plainText: String?
    // Имена файлов в папке кэша (для RTF/HTML, картинок)
    let rtfFileName: String?
    let htmlFileName: String?
    let imageFileName: String?
    // Пути к скопированным файлам
    let filePaths: [String]?
    
    var singleLineTitle: String {
        switch type {
        case .text:
            let cleaned = (plainText ?? "")
                .replacingOccurrences(of: "\n", with: " ")
                .replacingOccurrences(of: "\r", with: " ")
                .replacingOccurrences(of: "\t", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return cleaned.isEmpty ? "Empty text" : cleaned
        case .image:
            return "Image (\(formattedDate))"
        case .file:
            guard let paths = filePaths, !paths.isEmpty else { return "File" }
            let names = paths.map { URL(fileURLWithPath: $0).lastPathComponent }
            if names.count == 1 {
                return names[0]
            } else {
                return "\(names[0]) (+\(names.count - 1))"
            }
        }
    }
    
    private var formattedDate: String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
