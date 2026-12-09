//
//  PopupView.swift
//  Shelf
//
//  Created by driz on 09.12.2026.
//

import SwiftUI

struct PopupView: View {
    @ObservedObject var manager = ClipboardManager.shared
    @ObservedObject var lang = LanguageManager.shared
    @State private var hoveredItem: ClipboardItem? = nil
    
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            // Левая панель: основной список
            VStack(spacing: 0) {
                if manager.items.isEmpty {
                    Text(lang.localized("empty_history"))
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(manager.items.enumerated()), id: \.element.id) { index, item in
                                ClipboardRowView(
                                    item: item,
                                    index: index,
                                    isHovered: hoveredItem?.id == item.id,
                                    onSelect: {
                                        PopupPanelController.shared.selectAndPaste(item: item)
                                    },
                                    onPin: {
                                        manager.togglePin(item: item)
                                    },
                                    onDelete: {
                                        if hoveredItem?.id == item.id {
                                            hoveredItem = nil
                                        }
                                        manager.deleteItem(item: item)
                                    }
                                )
                                .onHover { hovering in
                                    if hovering {
                                        hoveredItem = item
                                    }
                                }
                            }
                        }
                        .padding(6)
                    }
                }
            }
            .frame(width: 340, height: 420)
            .background(.ultraThickMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.primary.opacity(0.15), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.25), radius: 12, x: 0, y: 6)
            
            // Правая панель: предпросмотр при наведении
            if let item = hoveredItem {
                PreviewCardView(item: item)
                    .frame(width: 290, height: 320)
                    .background(.ultraThickMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.2), radius: 10, x: 0, y: 4)
                    .transition(.opacity.animation(.easeInOut(duration: 0.12)))
            }
            
            Spacer(minLength: 0)
        }
        .frame(width: 640, height: 420, alignment: .leading)
        .onAppear {
            hoveredItem = manager.items.first
        }
    }
}

struct ClipboardRowView: View {
    let item: ClipboardItem
    let index: Int
    let isHovered: Bool
    let onSelect: () -> Void
    let onPin: () -> Void
    let onDelete: () -> Void
    
    var shortcutLabel: String? {
        if index < 9 { return "⌘\(index + 1)" }
        if index == 9 { return "⌘0" }
        return nil
    }
    
    var iconName: String {
        switch item.type {
        case .text: return "doc.text"
        case .image: return "photo"
        case .file: return "folder"
        }
    }
    
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: iconName)
                .font(.system(size: 11))
                .foregroundColor(item.isPinned ? .orange : .secondary)
                .frame(width: 14)
            
            // Строго 1 строка высоты
            Text(item.singleLineTitle)
                .font(.system(size: 12.5))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            if isHovered || item.isPinned {
                Button(action: onPin) {
                    Image(systemName: item.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 10))
                        .foregroundColor(item.isPinned ? .orange : .secondary)
                }
                .buttonStyle(.plain)
            }
            
            if isHovered {
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 10))
                        .foregroundColor(.red.opacity(0.8))
                }
                .buttonStyle(.plain)
            }
            
            if let shortcut = shortcutLabel {
                Text(shortcut)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(Color.primary.opacity(0.08))
                    .cornerRadius(4)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 26) // Фиксированная высота под 1 строку текста
        .background(isHovered ? Color.accentColor.opacity(0.22) : Color.clear)
        .cornerRadius(6)
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect()
        }
    }
}

struct PreviewCardView: View {
    let item: ClipboardItem
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch item.type {
            case .text:
                ScrollView {
                    if let attr = ClipboardManager.shared.loadAttributedText(for: item) {
                        Text(AttributedString(attr))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        Text(item.plainText ?? "")
                            .font(.system(size: 12))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                
            case .image:
                if let nsImage = ClipboardManager.shared.loadImage(for: item) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .cornerRadius(6)
                }
                
            case .file:
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(item.filePaths ?? [], id: \.self) { path in
                            HStack(spacing: 6) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: path))
                                    .resizable()
                                    .frame(width: 20, height: 20)
                                VStack(alignment: .leading) {
                                    Text(URL(fileURLWithPath: path).lastPathComponent)
                                        .font(.system(size: 12, weight: .medium))
                                        .lineLimit(1)
                                    Text(path)
                                        .font(.system(size: 10))
                                        .foregroundColor(.secondary)
                                        .lineLimit(2)
                                }
                            }
                        }
                    }
                }
            }
        }
        .padding(12)
    }
}
