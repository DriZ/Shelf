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
    @State private var previewItem: ClipboardItem? = nil
    @State private var previewWorkItem: DispatchWorkItem?
    @State private var keyMonitor: Any? = nil
    @State private var searchQuery: String = ""
    @State private var isKeyboardNavigating: Bool = false
    @State private var keyboardNavLockUntil: Date = .distantPast
    @State private var selectedTab: ShelfTab = .clipboard
    @StateObject private var colorPickerStore = ColorPickerStore()
    @FocusState private var isSearchFocused: Bool

    private var filteredItems: [ClipboardItem] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return manager.items }
        return manager.items.filter { item in
            (item.plainText ?? "").localizedCaseInsensitiveContains(query)
        }
    }
    
    private func schedulePreviewUpdate(for item: ClipboardItem) {
        previewWorkItem?.cancel()
        let work = DispatchWorkItem {
            previewItem = item
        }
        previewWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: work)
    }
    
    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard selectedTab == .clipboard else { return event }
            guard !manager.items.isEmpty else { return event }
            
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let hasCommand = flags.contains(.command)
            let hasOtherModifier = flags.intersection([.control, .option]).isEmpty == false
            let key = event.charactersIgnoringModifiers?.lowercased()

            let isFindKey = (event.keyCode == 3) || (key == "f")
            let isPinKey = (event.keyCode == 35) || (key == "p")
            let isCopyKey = (event.keyCode == 8) || (key == "c")

            if hasCommand && !hasOtherModifier && isFindKey {
                isSearchFocused = true
                return nil
            }

            if hasCommand && !hasOtherModifier && isPinKey {
                togglePinCurrentSelection()
                return nil
            }
            
            if hasCommand && !hasOtherModifier && isCopyKey && !isSearchFocused {
                copyCurrentSelection()
                return nil
            }
            
            if !hasCommand && !hasOtherModifier {
                switch event.keyCode {
                case 44: // '/' -> фокус на поиске
                    if !isSearchFocused {
                        isSearchFocused = true
                        return nil
                    }
                case 35: // 'p' -> закрепить / открепить, если не вводим текст в поиске
                    if !isSearchFocused && searchQuery.isEmpty {
                        togglePinCurrentSelection()
                        return nil
                    }
                case 125: // Стрелка вниз
                    moveSelection(by: 1)
                    return nil
                case 126: // Стрелка вверх
                    moveSelection(by: -1)
                    return nil
                case 36, 76: // Return / Enter
                    if let target = hoveredItem ?? filteredItems.first {
                        PopupPanelController.shared.selectAndPaste(item: target)
                    }
                    return nil
                case 51: // Backspace / Delete
                    if !isSearchFocused && searchQuery.isEmpty {
                        deleteCurrentSelection()
                        return nil
                    }
                default:
                    break
                }
            }
            
            return event
        }
    }
    
    private func deleteCurrentSelection() {
        let items = filteredItems
        guard !items.isEmpty else { return }
        
        let currentIndex = hoveredItem.flatMap { current in
            items.firstIndex(where: { $0.id == current.id })
        } ?? 0
        
        let target = items[currentIndex]
        let nextCandidate: ClipboardItem? = {
            let remaining = items.filter { $0.id != target.id }
            guard !remaining.isEmpty else { return nil }
            let clampedIndex = min(currentIndex, remaining.count - 1)
            return remaining[clampedIndex]
        }()
        
        manager.deleteItem(item: target)
        hoveredItem = nextCandidate
        if let nextCandidate {
            schedulePreviewUpdate(for: nextCandidate)
        } else {
            previewItem = nil
        }
    }

    private func removeKeyMonitor() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
    }

    private func moveSelection(by delta: Int) {
        let items = filteredItems
        guard !items.isEmpty else { return }
        
        let currentIndex = hoveredItem.flatMap { current in
            items.firstIndex(where: { $0.id == current.id })
        } ?? 0
        
        let nextIndex = max(0, min(items.count - 1, currentIndex + delta))
        let nextItem = items[nextIndex]
        isKeyboardNavigating = true
        keyboardNavLockUntil = Date().addingTimeInterval(0.3)
        
        if hoveredItem?.id != nextItem.id {
            hoveredItem = nextItem
            schedulePreviewUpdate(for: nextItem)
        }
    }
    
    private func togglePinCurrentSelection() {
        let items = filteredItems
        guard !items.isEmpty else { return }
        
        let target = hoveredItem ?? items.first!
        manager.togglePin(item: target)
    }
    
    private func copyCurrentSelection() {
        let items = filteredItems
        guard !items.isEmpty else { return }

        let target = hoveredItem ?? items.first!
        manager.copyToPasteboardAndPromote(item: target)
        hoveredItem = target
        previewItem = target
        isKeyboardNavigating = true
    }
    
    private let railWidth: CGFloat = 40
    private let panelWidth: CGFloat = 340
    private let panelHeight: CGFloat = 420
    private let panelSpacing: CGFloat = 8

    private var totalPopupWidth: CGFloat {
        railWidth + panelSpacing + panelWidth + panelSpacing + panelWidth
    }

    var body: some View {
        HStack(alignment: .top, spacing: panelSpacing) {
            SidebarTabRail(selectedTab: $selectedTab)
                .frame(width: railWidth, height: panelHeight)

            if selectedTab == .clipboard {
                // Левая панель: основной список
                VStack(spacing: 0) {
                    if manager.items.isEmpty {
                        Text(lang.localized("empty_history"))
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .foregroundColor(.secondary)
                                .font(.system(size: 12))
                            TextField(lang.localized("filter") + " (⌘+F)", text: $searchQuery)
                                .textFieldStyle(.plain)
                                .font(.system(size: 12))
                                .focused($isSearchFocused)
                            if !searchQuery.isEmpty {
                                Button {
                                    searchQuery = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.secondary)
                                        .font(.system(size: 12))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.06))
                        .cornerRadius(6)
                        .padding(.horizontal, 8)
                        .padding(.top, 8)
                        .onChange(of: searchQuery) { _ in
                            let next = filteredItems.first
                            hoveredItem = next
                            if let next {
                                schedulePreviewUpdate(for: next)
                            } else {
                                previewItem = nil
                            }
                        }

                        ClipboardListScrollView(
                            items: filteredItems,
                            hoveredItem: $hoveredItem,
                            isKeyboardNavigating: $isKeyboardNavigating,
                            keyboardNavLockUntil: $keyboardNavLockUntil,
                            onHoverItem: { item in
                                isKeyboardNavigating = false
                                if hoveredItem?.id != item.id {
                                    hoveredItem = item
                                    schedulePreviewUpdate(for: item)
                                }
                            },
                            onSelectItem: { item in
                                PopupPanelController.shared.selectAndPaste(item: item)
                            },
                            onCopyItem: { item in
                                manager.copyToPasteboardAndPromote(item: item)
                                hoveredItem = item
                                previewItem = item
                            },
                            onPinItem: { item in
                                manager.togglePin(item: item)
                            },
                            onDeleteItem: { item in
                                manager.deleteItem(item: item)
                            }
                        )
                    }
                }
                .frame(width: panelWidth, height: panelHeight)
                .background(.ultraThickMaterial)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                )

                // Правая панель: предпросмотр при наведении
                if let activePreview = previewItem ?? hoveredItem ?? manager.items.first {
                    PreviewCardView(item: activePreview)
                        .id(activePreview.id)
                        .frame(width: panelWidth, height: panelHeight)
                        .background(.regularMaterial)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .opacity(hoveredItem == nil ? 0 : 1)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                        )
                }
            } else {
                ColorPickerPanelView(store: colorPickerStore)
                    .frame(width: panelWidth, height: panelHeight)
                    .background(.ultraThickMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                    )

                ColorPickerContrastPreviewView(store: colorPickerStore)
                    .frame(width: panelWidth, height: panelHeight)
                    .background(.regularMaterial)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                    )
            }
        }
        .frame(width: totalPopupWidth, height: panelHeight, alignment: .leading)
        .onAppear {
            hoveredItem = manager.items.first
            previewItem = manager.items.first
            installKeyMonitor()
        }
        .onDisappear {
            removeKeyMonitor()
        }
        .onReceive(NotificationCenter.default.publisher(for: .clipboardHistoryDidClear)) { _ in
            if hoveredItem != nil {
                hoveredItem = nil
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .popupDidOpen)) { notification in
            if let tab = notification.userInfo?["tab"] as? ShelfTab {
                selectedTab = tab
            } else {
                selectedTab = .clipboard
            }
        }
    }
}

struct ClipboardRowView: View {
    let item: ClipboardItem
    let index: Int
    let isHovered: Bool
    let onSelect: () -> Void
    let onCopy: () -> Void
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
            
            Text(item.singleLineTitle)
                .font(.system(size: 12.5))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
                .help(LanguageManager.shared.localized("paste") + " (↩)")
            
            if isHovered || item.isPinned {
                Button(action: onPin) {
                    Image(systemName: item.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 10))
                        .foregroundColor(item.isPinned ? .orange : .secondary)
                }
                .buttonStyle(.plain)
                .help(LanguageManager.shared.localized("pin") + " (⌘+P)")
            }
            
            if isHovered {
                Button(action: onCopy) {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
                .help(LanguageManager.shared.localized("copy") + " (⌘+C)")
                
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 10))
                        .foregroundColor(.red.opacity(0.8))
                }
                .buttonStyle(.plain)
                .help(LanguageManager.shared.localized("delete") + " (⌫)")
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

private struct ClipboardListScrollView: View {
    let items: [ClipboardItem]
    @Binding var hoveredItem: ClipboardItem?
    @Binding var isKeyboardNavigating: Bool
    @Binding var keyboardNavLockUntil: Date
    let onHoverItem: (ClipboardItem) -> Void
    let onSelectItem: (ClipboardItem) -> Void
    let onCopyItem: (ClipboardItem) -> Void
    let onPinItem: (ClipboardItem) -> Void
    let onDeleteItem: (ClipboardItem) -> Void

    @State private var edgeScrollDirection: Int = 0
    @State private var edgeScrollTimer: Timer?
    @State private var listViewportHeight: CGFloat = 0

    private let edgeThreshold: CGFloat = 28

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                itemsList
            }
            .background(viewportHeightReader)
            .onContinuousHover(coordinateSpace: .local) { phase in
                keyboardNavLockUntil = .distantPast
                handleHoverPhase(phase, proxy: proxy)
            }
            .onChange(of: hoveredItem?.id) { newID in
                guard isKeyboardNavigating, let newID else { return }
                withAnimation(.easeOut(duration: 0.08)) {
                    proxy.scrollTo(newID, anchor: .center)
                }
            }
            .onDisappear {
                stopEdgeScroll()
            }
        }
    }

    private var itemsList: some View {
        LazyVStack(spacing: 2) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                rowView(for: item, at: index)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 6)
    }

    private func rowView(for item: ClipboardItem, at index: Int) -> some View {
        ClipboardRowView(
            item: item,
            index: index,
            isHovered: hoveredItem?.id == item.id,
            onSelect: { onSelectItem(item) },
            onCopy: { onCopyItem(item) },
            onPin: { onPinItem(item) },
            onDelete: { onDeleteItem(item) }
        )
        .id(item.id)
        .onHover { hovering in
            guard hovering, Date() >= keyboardNavLockUntil else { return }
            onHoverItem(item)
        }
    }

    private var viewportHeightReader: some View {
        GeometryReader { geo in
            Color.clear
                .onAppear {
                    listViewportHeight = geo.size.height
                }
                .onChange(of: geo.size.height) { newHeight in
                    listViewportHeight = newHeight
                }
        }
    }

    private func handleHoverPhase(_ phase: HoverPhase, proxy: ScrollViewProxy) {
        switch phase {
        case .active(let location):
            guard listViewportHeight > 0 else { return }
            if location.y <= edgeThreshold {
                startEdgeScroll(direction: -1, proxy: proxy)
            } else if location.y >= listViewportHeight - edgeThreshold {
                startEdgeScroll(direction: 1, proxy: proxy)
            } else {
                stopEdgeScroll()
            }
        case .ended:
            stopEdgeScroll()
        }
    }

    private func startEdgeScroll(direction: Int, proxy: ScrollViewProxy) {
        guard direction != 0 else {
            stopEdgeScroll()
            return
        }
        guard edgeScrollDirection != direction || edgeScrollTimer == nil else { return }

        stopEdgeScroll()
        edgeScrollDirection = direction

        let timer = Timer(timeInterval: 0.05, repeats: true) { _ in
            Task { @MainActor in
                stepEdgeScroll(direction: direction, proxy: proxy)
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        edgeScrollTimer = timer
    }

    private func stopEdgeScroll() {
        edgeScrollTimer?.invalidate()
        edgeScrollTimer = nil
        edgeScrollDirection = 0
    }

    private func stepEdgeScroll(direction: Int, proxy: ScrollViewProxy) {
        guard !items.isEmpty else {
            stopEdgeScroll()
            return
        }

        let anchorItem = hoveredItem ?? items.first!
        guard let currentIndex = items.firstIndex(where: { $0.id == anchorItem.id }) else { return }

        let nextIndex = currentIndex + direction
        guard items.indices.contains(nextIndex) else {
            stopEdgeScroll()
            return
        }

        let nextItem = items[nextIndex]
        isKeyboardNavigating = false
        hoveredItem = nextItem
        onHoverItem(nextItem)

        let anchor: UnitPoint = direction > 0 ? .bottom : .top
        withAnimation(.linear(duration: 0.05)) {
            proxy.scrollTo(nextItem.id, anchor: anchor)
        }
    }
}

struct TextPreviewBody: View {
    let item: ClipboardItem
    @AppStorage("syntaxHighlightingEnabled") private var syntaxHighlightingEnabled: Bool = true
    @State private var highlightedText: AttributedString? = nil
    
    var body: some View {
        let raw = item.plainText ?? ""
        let snippet = raw.count > 4000 ? String(raw.prefix(4000)) : raw
        
        ScrollView(.vertical, showsIndicators: true) {
            Group {
                if syntaxHighlightingEnabled, let highlightedText {
                    Text(highlightedText)
                } else {
                    Text(snippet)
                        .font(.system(size: 12, design: .monospaced))
                }
            }
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task(id: "\(item.id.uuidString)_\(syntaxHighlightingEnabled)") {
            guard syntaxHighlightingEnabled else {
                highlightedText = nil
                return
            }
            let targetID = item.id
            let textToHighlight = raw
            SyntaxHighlighter.shared.highlightAsync(id: targetID, rawText: textToHighlight) { attr in
                DispatchQueue.main.async {
                    guard self.item.id == targetID, self.syntaxHighlightingEnabled else { return }
                    self.highlightedText = attr
                }
            }
        }
    }
}

struct PreviewCardView: View {
    let item: ClipboardItem
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch item.type {
            case .text:
                TextPreviewBody(item: item)
                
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
