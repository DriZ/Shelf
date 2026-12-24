//
//  ClipboardManager.swift
//  Shelf
//
//  Created by driz on 09.12.2026.
//

import Foundation
import AppKit
import SwiftUI
import Combine

final class ClipboardManager: ObservableObject {
    static let shared = ClipboardManager()
    
    @Published var items: [ClipboardItem] = []
    
    @AppStorage("maxHistorySize") var maxHistorySize: Int = 20 {
        didSet {
            objectWillChange.send()
            trimHistory()
        }
    }
    @AppStorage("saveText") var saveText: Bool = true
    @AppStorage("saveImages") var saveImages: Bool = true
    @AppStorage("saveFiles") var saveFiles: Bool = true
    @AppStorage("clearOnQuit") var clearOnQuit: Bool = false
    
    private var timer: Timer?
    private var lastChangeCount: Int = NSPasteboard.general.changeCount
    private var ignoreNextChange: Bool = false
    
    private let storageDir: URL
    private let metadataURL: URL
    
    private init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        storageDir = appSupport.appendingPathComponent("ClipboardManager", isDirectory: true)
        try? FileManager.default.createDirectory(at: storageDir, withIntermediateDirectories: true)
        metadataURL = storageDir.appendingPathComponent("history.json")
        
        loadHistory()
        startMonitoring()
    }
    
    func startMonitoring() {
        timer = Timer.scheduledTimer(withTimeInterval: 0.4, repeats: true) { [weak self] _ in
            self?.checkPasteboard()
        }
    }
    
    private func checkPasteboard() {
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChangeCount else { return }
        lastChangeCount = pb.changeCount
        
        if ignoreNextChange {
            ignoreNextChange = false
            return
        }
        
        // 1. Проверка на скопированные файлы (Finder)
        if saveFiles, let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty {
            let paths = urls.map { $0.path }
            addItem(ClipboardItem(
                id: UUID(),
                date: Date(),
                type: .file,
                isPinned: false,
                plainText: nil,
                rtfFileName: nil,
                htmlFileName: nil,
                imageFileName: nil,
                filePaths: paths
            ))
            return
        }
        
        // 2. Проверка на изображения (скриншоты или копирование картинки из браузера)
        // Важно: если скопирован файл картинки из Finder, он уже перехвачен выше как .file
        if saveImages, let image = NSImage(pasteboard: pb), let tiffData = image.tiffRepresentation,
           let bitmap = NSBitmapImageRep(data: tiffData),
           let pngData = bitmap.representation(using: .png, properties: [:]) {
            
            let fileName = "\(UUID().uuidString).png"
            let fileURL = storageDir.appendingPathComponent(fileName)
            try? pngData.write(to: fileURL)
            
            addItem(ClipboardItem(
                id: UUID(),
                date: Date(),
                type: .image,
                isPinned: false,
                plainText: nil,
                rtfFileName: nil,
                htmlFileName: nil,
                imageFileName: fileName,
                filePaths: nil
            ))
            return
        }
        
        // 3. Проверка на текст (с сохранением RTF и HTML)
        if saveText, let plain = pb.string(forType: .string), !plain.isEmpty {
            var rtfName: String? = nil
            var htmlName: String? = nil
            
            if let rtfData = pb.data(forType: .rtf) {
                let name = "\(UUID().uuidString).rtf"
                try? rtfData.write(to: storageDir.appendingPathComponent(name))
                rtfName = name
            }
            if let htmlData = pb.data(forType: .html) {
                let name = "\(UUID().uuidString).html"
                try? htmlData.write(to: storageDir.appendingPathComponent(name))
                htmlName = name
            }
            
            addItem(ClipboardItem(
                id: UUID(),
                date: Date(),
                type: .text,
                isPinned: false,
                plainText: plain,
                rtfFileName: rtfName,
                htmlFileName: htmlName,
                imageFileName: nil,
                filePaths: nil
            ))
        }
    }
    
    private func addItem(_ newItem: ClipboardItem) {
        DispatchQueue.main.async {
            // Если такой же незакрепленный элемент уже есть - удаляем старый дубликат
            if let existingIndex = self.items.firstIndex(where: { !$0.isPinned && self.isDuplicate($0, newItem) }) {
                let old = self.items.remove(at: existingIndex)
                self.deleteAssociatedFiles(for: old)
            }
            
            // Вставляем сразу после закрепленных элементов
            let insertIndex = self.items.firstIndex(where: { !$0.isPinned }) ?? self.items.count
            self.items.insert(newItem, at: insertIndex)
            
            self.trimHistory()
            self.saveHistory()
        }
    }
    
    private func isDuplicate(_ a: ClipboardItem, _ b: ClipboardItem) -> Bool {
        if a.type != b.type { return false }
        switch a.type {
        case .text: return a.plainText == b.plainText
        case .file: return a.filePaths == b.filePaths
        case .image: return false
        }
    }
    
    func togglePin(item: ClipboardItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        var updated = items.remove(at: index)
        updated.isPinned.toggle()
        
        if updated.isPinned {
            items.insert(updated, at: 0)
        } else {
            let insertIndex = items.firstIndex(where: { !$0.isPinned }) ?? items.count
            items.insert(updated, at: insertIndex)
        }
        trimHistory()
        saveHistory()
    }
    
    func deleteItem(item: ClipboardItem) {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        let removed = items.remove(at: index)
        deleteAssociatedFiles(for: removed)
        saveHistory()
    }
    
    func clearHistory(keepPinned: Bool = false) {
        if keepPinned {
            let toRemove = items.filter { !$0.isPinned }
            toRemove.forEach { deleteAssociatedFiles(for: $0) }
            items.removeAll { !$0.isPinned }
        } else {
            items.forEach { deleteAssociatedFiles(for: $0) }
            items.removeAll()
        }
        saveHistory()
        NotificationCenter.default.post(name: .clipboardHistoryDidClear, object: nil)
    }
    
    private func trimHistory() {
        let limit = max(1, maxHistorySize)
        while items.count > limit {
            // Удаляем с конца (самые старые незакрепленные)
            if let lastUnpinnedIndex = items.lastIndex(where: { !$0.isPinned }) {
                let removed = items.remove(at: lastUnpinnedIndex)
                deleteAssociatedFiles(for: removed)
            } else {
                break // Все элементы закреплены
            }
        }
    }
    
    // Поместить элемент в системный буфер перед вставкой
    func copyToSystemPasteboard(_ item: ClipboardItem) {
        let pb = NSPasteboard.general
        pb.clearContents()
        ignoreNextChange = true
        
        switch item.type {
        case .text:
            if let rtfName = item.rtfFileName,
               let rtfData = try? Data(contentsOf: storageDir.appendingPathComponent(rtfName)) {
                pb.setData(rtfData, forType: .rtf)
            }
            if let htmlName = item.htmlFileName,
               let htmlData = try? Data(contentsOf: storageDir.appendingPathComponent(htmlName)) {
                pb.setData(htmlData, forType: .html)
            }
            if let plain = item.plainText {
                pb.setString(plain, forType: .string)
            }
            
        case .image:
            if let imgName = item.imageFileName,
               let image = NSImage(contentsOf: storageDir.appendingPathComponent(imgName)) {
                pb.writeObjects([image])
            }
            
        case .file:
            if let paths = item.filePaths {
                let urls = paths.map { NSURL(fileURLWithPath: $0) }
                pb.writeObjects(urls)
            }
        }
        lastChangeCount = pb.changeCount
    }
    
    func loadImage(for item: ClipboardItem) -> NSImage? {
        guard let name = item.imageFileName else { return nil }
        return NSImage(contentsOf: storageDir.appendingPathComponent(name))
    }
    
    func loadAttributedText(for item: ClipboardItem) -> NSAttributedString? {
        if let rtfName = item.rtfFileName,
           let data = try? Data(contentsOf: storageDir.appendingPathComponent(rtfName)),
           let attr = try? NSAttributedString(data: data, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) {
            return attr
        }
        return nil
    }
    
    private func deleteAssociatedFiles(for item: ClipboardItem) {
        [item.rtfFileName, item.htmlFileName, item.imageFileName].compactMap { $0 }.forEach { name in
            try? FileManager.default.removeItem(at: storageDir.appendingPathComponent(name))
        }
    }
    
    private func saveHistory() {
        if let data = try? JSONEncoder().encode(items) {
            try? data.write(to: metadataURL)
        }
    }
    
    private func loadHistory() {
        if let data = try? Data(contentsOf: metadataURL),
           let decoded = try? JSONDecoder().decode([ClipboardItem].self, from: data) {
            items = decoded
        }
    }
    
    func copyToPasteboardAndPromote(item: ClipboardItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()

        switch item.type {
        case .text:
            pasteboard.setString(item.plainText ?? "", forType: .string)
        case .image:
            if let image = loadImage(for: item) {
                pasteboard.writeObjects([image])
            }
        case .file:
            let urls = (item.filePaths ?? []).map { URL(fileURLWithPath: $0) }
            pasteboard.writeObjects(urls as [NSURL])
        }

        lastChangeCount = pasteboard.changeCount

        items.removeAll { $0.id == item.id }
        if item.isPinned {
            items.insert(item, at: 0)
        } else {
            let firstUnpinnedIndex = items.firstIndex(where: { !$0.isPinned }) ?? items.endIndex
            items.insert(item, at: firstUnpinnedIndex)
        }
    }
}

extension Notification.Name {
    static let clipboardHistoryDidClear = Notification.Name("clipboardHistoryDidClear")
}

extension Notification.Name {
    static let popupDidOpen = Notification.Name("shelf.popupDidOpen")
}
