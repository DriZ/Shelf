//
//  SyntaxHighlighter.swift
//  Shelf
//
//  Created by driz on 10.12.2026.
//

import Foundation
import SwiftUI

enum HighlightKind: String {
    case plain
    case markdown
    case json
    case code
}

final class SyntaxHighlighter {
    static let shared = SyntaxHighlighter()
    
    private let cache = NSCache<NSString, NSAttributedStringWrapper>()
    private let queue = DispatchQueue(label: "driz.pp.ua.Shelf.highlighter", qos: .userInitiated)
    
    private init() {
        cache.countLimit = 100
    }
    
    func detectKind(for text: String) -> HighlightKind {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .plain }
        
        // 1. JSON
        if (trimmed.hasPrefix("{") && trimmed.hasSuffix("}")) ||
           (trimmed.hasPrefix("[") && trimmed.hasSuffix("]")) {
            if let data = trimmed.data(using: .utf8),
               (try? JSONSerialization.jsonObject(with: data)) != nil {
                return .json
            }
        }
        
        // 2. Код (проверяем ДО Markdown, чтобы '#' в строках/регулярках не давал ложный .markdown)
        let strongCodePatterns = [
            #"\b(import|from|include|using|package)\b"#,
            #"\b(final\s+class|class|struct|enum|protocol|extension|func|def|fn|let|var|const)\b"#,
            #"@(State|Binding|ObservedObject|StateObject|Published|EnvironmentObject|MainActor)\b"#,
            #"\b(if|else|switch|case|for|while|return|guard|async|await|try|catch|throw|private|public|internal|override)\b"#,
            #"(->|=>|\{\s*$\vert{};\s*$)"#,
            #"\b(SELECT|FROM|WHERE|JOIN|LEFT\s+JOIN|INNER\s+JOIN|GROUP\s+BY|ORDER\s+BY|INSERT\s+INTO|UPDATE|DELETE\s+FROM|CREATE\s+TABLE|ALTER\s+TABLE)\b"#
        ]
        for pattern in strongCodePatterns {
            if trimmed.range(of: pattern, options: .regularExpression) != nil {
                return .code
            }
        }
        
        // 3. Markdown
        if trimmed.contains("```") {
            return .markdown
        }
        // Внутри detectKind(for:), после strongCodePatterns:
        let markdownStrongPatterns = [
            #"(?m)^#{1,6}\s+\S+"#,
            #"(?m)^\s*[-*+]\s+[[ xX]]"#,
            #"(?m)^\s*\d+\.\s+\S+"#,
            #"(\*\*|__).+?(\*\*|__)"#,
            #"~~.+?~~"#,
            #"\[[^\]]+\]\([^)]+\)"#
        ]
        for pattern in markdownStrongPatterns {
            if trimmed.range(of: pattern, options: .regularExpression) != nil {
                return .markdown
            }
        }
        if trimmed.contains("```") || trimmed.range(of: #"(?m)^\s*[-*+]\s+\S+"#, options: .regularExpression) != nil {
            return .markdown
        }
        
        return .plain
    }

    private func buildAttributedString(from text: String, kind: HighlightKind) -> NSAttributedString {
        let baseFont = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        let result = NSMutableAttributedString(
            string: text,
            attributes: [
                .font: baseFont,
                .foregroundColor: NSColor.labelColor
            ]
        )
        let fullRange = NSRange(location: 0, length: result.length)
        
        switch kind {
        case .plain:
            break
            
        case .json:
            applyRegex(#""[^"\\]*(\\.[^"\\]*)*"\s*:"#, in: text, to: result, range: fullRange, color: .systemTeal)
            applyRegex(#":\s*"[^"\\]*(\\.[^"\\]*)*""#, in: text, to: result, range: fullRange, color: .systemGreen)
            applyRegex(#"\b(true|false|null|-?\d+(\.\d+)?)\b"#, in: text, to: result, range: fullRange, color: .systemOrange)
            
        case .markdown:
            applyRegex(#"(?m)^#{1,6}\s+.*$"#, in: text, to: result, range: fullRange, color: .systemBlue, bold: true)
            applyRegex(#"(?m)^\s*([-*+]\s+\[[ xX]\]|[-*+]|\d+\.)\s"#, in: text, to: result, range: fullRange, color: .systemOrange, bold: true)
            applyRegex(#"~~[^~\n]+~~"#, in: text, to: result, range: fullRange, color: .systemGray)
            applyRegex(#"(\*\*\*[^*\n]+\*\*\*|\*\*[^*\n]+\*\*|__[^_\n]+__)"#, in: text, to: result, range: fullRange, color: .systemPink, bold: true)
            applyRegex(#"(?<!\w)(\*[^*\n]+\*|_[^_\n]+_)(?!\w)"#, in: text, to: result, range: fullRange, color: .systemTeal)
            applyRegex(#"`[^`\n]+`"#, in: text, to: result, range: fullRange, color: .systemPink)
            applyRegex(#"(?ms)^```.*?^```"#, in: text, to: result, range: fullRange, color: .systemTeal)
            applyRegex(#"\[[^\]]+\]\([^)]+\)"#, in: text, to: result, range: fullRange, color: .systemIndigo)
            
        case .code:
            applyRegex(#"(?m)(//.*$|#.*$)"#, in: text, to: result, range: fullRange, color: .systemGray)
            applyRegex(#""[^"\\]*(\\.[^"\\]*)*"|'[^'\\]*(\\.[^'\\]*)*'"#, in: text, to: result, range: fullRange, color: .systemGreen)
            let keywords = #"(@(State|Binding|ObservedObject|StateObject|Published|EnvironmentObject|MainActor)|\b(import|from|class|struct|enum|protocol|extension|func|def|fn|let|var|const|if|else|switch|case|for|while|return|guard|async|await|public|private|internal|fileprivate|open|final|override|init|some|true|false|nil|null|None|SELECT|FROM|WHERE|JOIN|LEFT|RIGHT|INNER|OUTER|ON|GROUP|BY|ORDER|ASC|DESC|LIMIT|INSERT|INTO|VALUES|UPDATE|SET|DELETE|CREATE|TABLE|ALTER|DROP|AS|AND|OR|NOT|IN|IS|NULL)\b)"#
            applyRegex(keywords, in: text, to: result, range: fullRange, color: .systemPink, bold: true)
            applyRegex(#"\b[A-Z][A-Za-z0-9_]*\b"#, in: text, to: result, range: fullRange, color: .systemTeal)
            applyRegex(#"\b\d+(\.\d+)?\b"#, in: text, to: result, range: fullRange, color: .systemOrange)
            applyRegex(#"(?m)(//.*$|#.*$|--.*$)"#, in: text, to: result, range: fullRange, color: .systemGray)
            applyRegex(#"\{\{[^}\n]+\}\}"#, in: text, to: result, range: fullRange, color: .systemTeal)
            applyRegex(keywords, in: text, to: result, range: fullRange, color: .systemPink, bold: true)
        }
        
        return result
    }
    
    func highlightAsync(
        id: UUID,
        rawText: String,
        completion: @escaping (AttributedString?) -> Void
    ) {
        let maxChars = 4000
        let sample = rawText.count > maxChars ? String(rawText.prefix(maxChars)) : rawText
        let cacheKey = "\(id.uuidString)_\(sample.hashValue)" as NSString
        
        if let cached = cache.object(forKey: cacheKey) {
            completion(AttributedString(cached.attributedString))
            return
        }
        
        queue.async { [weak self] in
            guard let self = self else { return }
            let kind = self.detectKind(for: sample)
            guard kind != .plain else {
                DispatchQueue.main.async {
                    completion(nil)
                }
                return
            }
            
            let attr = self.buildAttributedString(from: sample, kind: kind)
            self.cache.setObject(NSAttributedStringWrapper(attr), forKey: cacheKey)
            
            let result = AttributedString(attr)
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }
    
    private func applyRegex(
        _ pattern: String,
        in source: String,
        to target: NSMutableAttributedString,
        range: NSRange,
        color: NSColor,
        bold: Bool = false
    ) {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return }
        let matches = regex.matches(in: source, options: [], range: range)
        let font = bold
            ? NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold)
            : NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        
        for match in matches {
            target.addAttribute(.foregroundColor, value: color, range: match.range)
            if bold {
                target.addAttribute(.font, value: font, range: match.range)
            }
        }
    }
}

private final class NSAttributedStringWrapper: NSObject {
    let attributedString: NSAttributedString
    init(_ attributedString: NSAttributedString) {
        self.attributedString = attributedString
    }
}
