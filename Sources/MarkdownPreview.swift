import Foundation
import SwiftUI

struct MarkdownPreview: View {
    @Bindable var store: MarkdownStore
    var fontSize: Double
    let markdown: String
    let onReferenceSelected: (Note) -> Void

    private var blocks: [MarkdownBlock] {
        MarkdownParser.parse(markdown)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                MarkdownBlockView(
                    store: store,
                    fontSize: fontSize,
                    block: block,
                    onReferenceSelected: onReferenceSelected
                )
            }
        }
    }
}

private enum MarkdownBlock {
    case blank
    case heading(level: Int, text: String)
    case paragraph(String)
    case blockquote(String)
    case unorderedList([String])
    case orderedList([String])
    case taskList([(checked: Bool, text: String)])
    case horizontalRule
    case fencedCode(String)
    case table(headers: [String], rows: [[String]])
    case footnote(String, String)
    case definition(term: String, definition: String)
}

private enum MarkdownParser {
    static func parse(_ markdown: String) -> [MarkdownBlock] {
        let lines = markdown.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        var blocks: [MarkdownBlock] = []
        var index = 0

        while index < lines.count {
            let line = lines[index]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                blocks.append(.blank)
                index += 1
                continue
            }

            if trimmed.hasPrefix("```") {
                var codeLines: [String] = []
                index += 1
                while index < lines.count, lines[index].trimmingCharacters(in: .whitespaces).hasPrefix("```") == false {
                    codeLines.append(lines[index])
                    index += 1
                }
                if index < lines.count { index += 1 }
                blocks.append(.fencedCode(codeLines.joined(separator: "\n")))
                continue
            }

            if isHorizontalRule(trimmed) {
                blocks.append(.horizontalRule)
                index += 1
                continue
            }

            if let heading = heading(from: trimmed) {
                blocks.append(.heading(level: heading.level, text: heading.text))
                index += 1
                continue
            }

            if trimmed.hasPrefix("|"), let table = table(from: lines, start: index) {
                blocks.append(table.block)
                index = table.nextIndex
                continue
            }

            if let footnote = footnote(from: trimmed) {
                blocks.append(.footnote(footnote.id, footnote.text))
                index += 1
                continue
            }

            if index + 1 < lines.count, lines[index + 1].trimmingCharacters(in: .whitespaces).hasPrefix(": ") {
                blocks.append(.definition(term: trimmed, definition: String(lines[index + 1].trimmingCharacters(in: .whitespaces).dropFirst(2))))
                index += 2
                continue
            }

            if trimmed.hasPrefix(">") {
                blocks.append(.blockquote(String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)))
                index += 1
                continue
            }

            if let task = taskItem(from: trimmed) {
                var items = [task]
                index += 1
                while index < lines.count, let next = taskItem(from: lines[index].trimmingCharacters(in: .whitespaces)) {
                    items.append(next)
                    index += 1
                }
                blocks.append(.taskList(items))
                continue
            }

            if let unordered = unorderedItem(from: trimmed) {
                var items = [unordered]
                index += 1
                while index < lines.count, let next = unorderedItem(from: lines[index].trimmingCharacters(in: .whitespaces)) {
                    items.append(next)
                    index += 1
                }
                blocks.append(.unorderedList(items))
                continue
            }

            if let ordered = orderedItem(from: trimmed) {
                var items = [ordered]
                index += 1
                while index < lines.count, let next = orderedItem(from: lines[index].trimmingCharacters(in: .whitespaces)) {
                    items.append(next)
                    index += 1
                }
                blocks.append(.orderedList(items))
                continue
            }

            var paragraph = [line]
            index += 1
            while index < lines.count {
                let next = lines[index]
                let nextTrimmed = next.trimmingCharacters(in: .whitespaces)
                if nextTrimmed.isEmpty
                    || nextTrimmed.hasPrefix("#")
                    || nextTrimmed.hasPrefix(">")
                    || nextTrimmed.hasPrefix("```")
                    || nextTrimmed.hasPrefix("|")
                    || isHorizontalRule(nextTrimmed)
                    || taskItem(from: nextTrimmed) != nil
                    || unorderedItem(from: nextTrimmed) != nil
                    || orderedItem(from: nextTrimmed) != nil
                    || footnote(from: nextTrimmed) != nil {
                    break
                }
                paragraph.append(next)
                index += 1
            }
            blocks.append(.paragraph(paragraph.joined(separator: "\n")))
        }

        return blocks
    }

    private static func heading(from line: String) -> (level: Int, text: String)? {
        let hashes = line.prefix { $0 == "#" }.count
        guard (1...6).contains(hashes), line.dropFirst(hashes).hasPrefix(" ") else { return nil }
        let raw = String(line.dropFirst(hashes + 1))
        return (hashes, raw.replacingOccurrences(of: #"\s+\{#[^}]+\}$"#, with: "", options: .regularExpression))
    }

    private static func isHorizontalRule(_ line: String) -> Bool {
        let normalized = line.replacingOccurrences(of: " ", with: "")
        return normalized == "---" || normalized == "***" || normalized == "___"
    }

    private static func unorderedItem(from line: String) -> String? {
        for marker in ["- ", "* ", "+ "] where line.hasPrefix(marker) {
            return String(line.dropFirst(marker.count))
        }
        return nil
    }

    private static func orderedItem(from line: String) -> String? {
        guard let match = line.range(of: #"^\d+\.\s+"#, options: .regularExpression) else { return nil }
        return String(line[match.upperBound...])
    }

    private static func taskItem(from line: String) -> (checked: Bool, text: String)? {
        let patterns: [(String, Bool)] = [
            (#"^[-*+]\s+\[x\]\s+"#, true),
            (#"^[-*+]\s+\[X\]\s+"#, true),
            (#"^[-*+]\s+\[ \]\s+"#, false),
            (#"^[-*+]\[x\]\s+"#, true),
            (#"^[-*+]\[X\]\s+"#, true),
            (#"^[-*+]\[ \]\s+"#, false),
            (#"^\[x\]\s+"#, true),
            (#"^\[X\]\s+"#, true),
            (#"^\[ \]\s+"#, false)
        ]
        for (pattern, checked) in patterns {
            if let match = line.range(of: pattern, options: .regularExpression) {
                return (checked, String(line[match.upperBound...]))
            }
        }
        return nil
    }

    private static func footnote(from line: String) -> (id: String, text: String)? {
        guard let match = line.range(of: #"^\[\^([^\]]+)\]:\s+"#, options: .regularExpression) else { return nil }
        let marker = String(line[match.lowerBound..<match.upperBound])
        let id = marker
            .replacingOccurrences(of: "[^", with: "")
            .replacingOccurrences(of: "]:", with: "")
            .trimmingCharacters(in: .whitespaces)
        return (id, String(line[match.upperBound...]))
    }

    private static func table(from lines: [String], start: Int) -> (block: MarkdownBlock, nextIndex: Int)? {
        guard start + 1 < lines.count else { return nil }
        let header = splitTableRow(lines[start])
        let separator = splitTableRow(lines[start + 1])
        guard header.count > 0, separator.count == header.count, separator.allSatisfy({ $0.replacingOccurrences(of: "-", with: "").replacingOccurrences(of: ":", with: "").trimmingCharacters(in: .whitespaces).isEmpty }) else {
            return nil
        }

        var rows: [[String]] = []
        var index = start + 2
        while index < lines.count, lines[index].trimmingCharacters(in: .whitespaces).hasPrefix("|") {
            rows.append(splitTableRow(lines[index]))
            index += 1
        }
        return (.table(headers: header, rows: rows), index)
    }

    private static func splitTableRow(_ line: String) -> [String] {
        var trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("|") { trimmed.removeFirst() }
        if trimmed.hasSuffix("|") { trimmed.removeLast() }
        return trimmed.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
    }
}

private struct MarkdownBlockView: View {
    @Bindable var store: MarkdownStore
    let fontSize: Double
    let block: MarkdownBlock
    let onReferenceSelected: (Note) -> Void

    var body: some View {
        switch block {
        case .blank:
            Spacer().frame(height: 6)
        case .heading(let level, let text):
            InlineMarkdown(store: store, fontSize: headingSize(level), text: text, onReferenceSelected: onReferenceSelected)
                .font(.system(size: headingSize(level)).weight(.semibold))
        case .paragraph(let text):
            InlineMarkdown(store: store, fontSize: fontSize, text: text, onReferenceSelected: onReferenceSelected)
                .font(.system(size: fontSize))
        case .blockquote(let text):
            HStack(alignment: .top, spacing: 8) {
                Rectangle().fill(.secondary.opacity(0.35)).frame(width: 3)
                InlineMarkdown(store: store, fontSize: fontSize, text: text, onReferenceSelected: onReferenceSelected)
                    .font(.system(size: fontSize))
                    .foregroundStyle(.secondary)
            }
        case .unorderedList(let items):
            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    listRow(marker: "•", text: item)
                }
            }
        case .orderedList(let items):
            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    listRow(marker: "\(index + 1).", text: item)
                }
            }
        case .taskList(let items):
            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: item.checked ? "checkmark.square" : "square")
                            .font(.system(size: fontSize))
                            .foregroundStyle(.secondary)
                        InlineMarkdown(store: store, fontSize: fontSize, text: item.text, onReferenceSelected: onReferenceSelected)
                            .font(.system(size: fontSize))
                    }
                }
            }
        case .horizontalRule:
            Divider().padding(.vertical, 4)
        case .fencedCode(let code):
            Text(code)
                .font(.system(size: fontSize - 1, design: .monospaced))
                .textSelection(.enabled)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.secondary.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 6))
        case .table(let headers, let rows):
            TablePreview(headers: headers, rows: rows, fontSize: fontSize)
        case .footnote(let id, let text):
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("[^\(id)]")
                    .font(.system(size: fontSize - 1, design: .monospaced))
                    .foregroundStyle(.secondary)
                InlineMarkdown(store: store, fontSize: fontSize, text: text, onReferenceSelected: onReferenceSelected)
            }
        case .definition(let term, let definition):
            VStack(alignment: .leading, spacing: 3) {
                Text(term).font(.system(size: fontSize).weight(.semibold))
                Text(definition).font(.system(size: fontSize)).foregroundStyle(.secondary)
            }
        }
    }

    private func listRow(marker: String, text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(marker)
                .font(.system(size: fontSize))
                .foregroundStyle(.secondary)
            InlineMarkdown(store: store, fontSize: fontSize, text: text, onReferenceSelected: onReferenceSelected)
                .font(.system(size: fontSize))
        }
    }

    private func headingSize(_ level: Int) -> Double {
        switch level {
        case 1: fontSize + 7
        case 2: fontSize + 5
        case 3: fontSize + 3
        case 4: fontSize + 2
        case 5: fontSize + 1
        default: fontSize
        }
    }
}

private struct TablePreview: View {
    let headers: [String]
    let rows: [[String]]
    let fontSize: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            tableRow(headers, isHeader: true)
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                tableRow(row, isHeader: false)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 4)
                .stroke(.secondary.opacity(0.35), lineWidth: 1)
        }
    }

    private func tableRow(_ cells: [String], isHeader: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                Text(cell)
                    .font(.system(size: fontSize).weight(isHeader ? .semibold : .regular))
                    .frame(minWidth: 80, maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                    .border(.secondary.opacity(0.25), width: 0.5)
            }
        }
    }
}

private struct InlineMarkdown: View {
    @Bindable var store: MarkdownStore
    let fontSize: Double
    let text: String
    let onReferenceSelected: (Note) -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            ForEach(Array(InlinePart.parse(text, store: store).enumerated()), id: \.offset) { _, part in
                switch part {
                case .text(let value, let style):
                    Text(value)
                        .font(.system(size: fontSize, design: style.isCode ? .monospaced : .default))
                        .fontWeight(style.isBold ? .semibold : .regular)
                        .strikethrough(style.isStrikethrough)
                        .underline(style.isUnderline)
                        .baselineOffset(style.baselineOffset(fontSize))
                        .projectionEffect(style.isItalic ? ProjectionTransform(CGAffineTransform(a: 1, b: 0, c: -0.18, d: 1, tx: 0, ty: 0)) : ProjectionTransform())
                        .foregroundStyle(style.isMuted ? .secondary : .primary)
                        .padding(.horizontal, style.isHighlighted || style.isCode ? 3 : 0)
                        .background((style.isHighlighted ? Color.yellow.opacity(0.35) : style.isCode ? Color.secondary.opacity(0.12) : Color.clear))
                        .clipShape(RoundedRectangle(cornerRadius: style.isHighlighted || style.isCode ? 3 : 0))
                        .textSelection(.enabled)
                case .reference(let title, let note):
                    if let note {
                        Button {
                            onReferenceSelected(note)
                        } label: {
                            Text(title)
                                .font(.system(size: fontSize))
                                .foregroundStyle(.blue)
                                .underline()
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text(title)
                            .font(.system(size: fontSize))
                            .foregroundStyle(.secondary)
                    }
                case .link(let title, let url):
                    Link(title, destination: url)
                        .font(.system(size: fontSize))
                case .image(let alt):
                    Label(alt.isEmpty ? "Image" : alt, systemImage: "photo")
                        .font(.system(size: fontSize))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

private enum InlinePart {
    case text(String, InlineStyle)
    case reference(title: String, note: Note?)
    case link(title: String, url: URL)
    case image(alt: String)

    static func parse(_ text: String, store: MarkdownStore) -> [InlinePart] {
        var parts: [InlinePart] = []
        var index = text.startIndex

        while index < text.endIndex {
            if let token = nextToken(in: text, from: index, store: store) {
                if index < token.range.lowerBound {
                    parts.append(contentsOf: styledParts(String(text[index..<token.range.lowerBound]), style: .plain))
                }
                parts.append(token.part)
                index = token.range.upperBound
            } else {
                parts.append(contentsOf: styledParts(String(text[index...]), style: .plain))
                break
            }
        }

        return parts
    }

    private static func nextToken(in text: String, from start: String.Index, store: MarkdownStore) -> (range: Range<String.Index>, part: InlinePart)? {
        let candidates = [
            referenceToken(in: text, from: start, store: store),
            imageToken(in: text, from: start),
            linkToken(in: text, from: start)
        ].compactMap { $0 }
        return candidates.min { $0.range.lowerBound < $1.range.lowerBound }
    }

    private static func referenceToken(in text: String, from start: String.Index, store: MarkdownStore) -> (range: Range<String.Index>, part: InlinePart)? {
        guard let open = text.range(of: "[[", range: start..<text.endIndex),
              let close = text.range(of: "]]", range: open.upperBound..<text.endIndex) else { return nil }
        let raw = String(text[open.upperBound..<close.lowerBound])
        let pieces = raw.split(separator: "|", maxSplits: 1).map(String.init)
        let id = pieces.count == 2 ? pieces[0] : nil
        let title = pieces.count == 2 ? pieces[1] : raw
        let note = id.flatMap { store.note(for: $0) } ?? store.note(titled: title)
        return (open.lowerBound..<close.upperBound, .reference(title: title, note: note))
    }

    private static func imageToken(in text: String, from start: String.Index) -> (range: Range<String.Index>, part: InlinePart)? {
        guard let open = text.range(of: "![", range: start..<text.endIndex),
              let mid = text.range(of: "](", range: open.upperBound..<text.endIndex),
              let close = text.range(of: ")", range: mid.upperBound..<text.endIndex) else { return nil }
        let alt = String(text[open.upperBound..<mid.lowerBound])
        return (open.lowerBound..<close.upperBound, .image(alt: alt))
    }

    private static func linkToken(in text: String, from start: String.Index) -> (range: Range<String.Index>, part: InlinePart)? {
        guard let open = text.range(of: "[", range: start..<text.endIndex),
              isPlainLinkOpenBracket(open.lowerBound, in: text),
              let mid = text.range(of: "](", range: open.upperBound..<text.endIndex),
              let close = text.range(of: ")", range: mid.upperBound..<text.endIndex) else { return nil }
        let title = String(text[open.upperBound..<mid.lowerBound])
        let rawURL = String(text[mid.upperBound..<close.lowerBound])
        guard let url = URL(string: rawURL) else { return nil }
        return (open.lowerBound..<close.upperBound, .link(title: title, url: url))
    }

    private static func isPlainLinkOpenBracket(_ index: String.Index, in text: String) -> Bool {
        if index == text.startIndex {
            return true
        }
        return text[text.index(before: index)] != "!"
    }

    private static func styledParts(_ text: String, style: InlineStyle) -> [InlinePart] {
        guard !text.isEmpty else { return [] }
        let delimiters: [(String, InlineStyle)] = [
            ("***", style.merged(.boldItalic)),
            ("**", style.merged(.bold)),
            ("~~", style.merged(.strikethrough)),
            ("==", style.merged(.highlighted)),
            ("`", style.merged(.code)),
            ("<ins>", style.merged(.underline)),
            ("*", style.merged(.italic)),
            ("~", style.merged(.subscriptText)),
            ("^", style.merged(.superscript))
        ]

        var earliest: (range: Range<String.Index>, delimiter: String, style: InlineStyle)?
        for (delimiter, newStyle) in delimiters {
            let closeDelimiter = delimiter == "<ins>" ? "</ins>" : delimiter
            guard let open = text.range(of: delimiter),
                  let close = text.range(of: closeDelimiter, range: open.upperBound..<text.endIndex) else { continue }
            if earliest == nil || open.lowerBound < earliest!.range.lowerBound {
                earliest = (open.lowerBound..<close.upperBound, delimiter, newStyle)
            }
        }

        guard let match = earliest else {
            return [.text(replaceEmojiAndFootnotes(text), style)]
        }

        let closeDelimiter = match.delimiter == "<ins>" ? "</ins>" : match.delimiter
        let openEnd = text.index(match.range.lowerBound, offsetBy: match.delimiter.count)
        let closeStart = text.index(match.range.upperBound, offsetBy: -closeDelimiter.count)
        var result: [InlinePart] = []
        result.append(contentsOf: styledParts(String(text[..<match.range.lowerBound]), style: style))
        result.append(contentsOf: styledParts(String(text[openEnd..<closeStart]), style: match.style))
        result.append(contentsOf: styledParts(String(text[match.range.upperBound...]), style: style))
        return result
    }

    private static func replaceEmojiAndFootnotes(_ text: String) -> String {
        text
            .replacingOccurrences(of: ":joy:", with: "😂")
            .replacingOccurrences(of: #"\[\^([^\]]+)\]"#, with: "[$1]", options: .regularExpression)
    }
}

private struct InlineStyle {
    let isBold: Bool
    let isItalic: Bool
    let isStrikethrough: Bool
    let isHighlighted: Bool
    let isCode: Bool
    let isUnderline: Bool
    let script: Script
    let isMuted: Bool

    enum Script {
        case normal
        case subscriptText
        case superscriptText
    }

    static let plain = InlineStyle(isBold: false, isItalic: false, isStrikethrough: false, isHighlighted: false, isCode: false, isUnderline: false, script: .normal, isMuted: false)
    static let bold = InlineStyle(isBold: true, isItalic: false, isStrikethrough: false, isHighlighted: false, isCode: false, isUnderline: false, script: .normal, isMuted: false)
    static let italic = InlineStyle(isBold: false, isItalic: true, isStrikethrough: false, isHighlighted: false, isCode: false, isUnderline: false, script: .normal, isMuted: false)
    static let boldItalic = InlineStyle(isBold: true, isItalic: true, isStrikethrough: false, isHighlighted: false, isCode: false, isUnderline: false, script: .normal, isMuted: false)
    static let strikethrough = InlineStyle(isBold: false, isItalic: false, isStrikethrough: true, isHighlighted: false, isCode: false, isUnderline: false, script: .normal, isMuted: false)
    static let highlighted = InlineStyle(isBold: false, isItalic: false, isStrikethrough: false, isHighlighted: true, isCode: false, isUnderline: false, script: .normal, isMuted: false)
    static let code = InlineStyle(isBold: false, isItalic: false, isStrikethrough: false, isHighlighted: false, isCode: true, isUnderline: false, script: .normal, isMuted: false)
    static let underline = InlineStyle(isBold: false, isItalic: false, isStrikethrough: false, isHighlighted: false, isCode: false, isUnderline: true, script: .normal, isMuted: false)
    static let subscriptText = InlineStyle(isBold: false, isItalic: false, isStrikethrough: false, isHighlighted: false, isCode: false, isUnderline: false, script: .subscriptText, isMuted: false)
    static let superscript = InlineStyle(isBold: false, isItalic: false, isStrikethrough: false, isHighlighted: false, isCode: false, isUnderline: false, script: .superscriptText, isMuted: false)

    func merged(_ other: InlineStyle) -> InlineStyle {
        InlineStyle(
            isBold: isBold || other.isBold,
            isItalic: isItalic || other.isItalic,
            isStrikethrough: isStrikethrough || other.isStrikethrough,
            isHighlighted: isHighlighted || other.isHighlighted,
            isCode: isCode || other.isCode,
            isUnderline: isUnderline || other.isUnderline,
            script: other.script == .normal ? script : other.script,
            isMuted: isMuted || other.isMuted
        )
    }

    func baselineOffset(_ fontSize: Double) -> Double {
        switch script {
        case .normal: 0
        case .subscriptText: -fontSize * 0.22
        case .superscriptText: fontSize * 0.28
        }
    }
}

struct QuoteCard: View {
    @Bindable var store: MarkdownStore
    let fontSize: Double
    let note: Note
    var depth = 0

    private var nestedNotes: [Note] {
        guard depth < 2 else { return [] }
        return store.referencedNotes(in: note.body).filter { $0.id != note.id }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(note.title)
                .font(.system(size: fontSize).weight(.semibold))
            Text(note.displayDate)
                .font(.caption)
                .foregroundStyle(.secondary)
            MarkdownPreview(
                store: store,
                fontSize: fontSize,
                markdown: note.body,
                onReferenceSelected: { _ in }
            )
            .lineLimit(5)

            ForEach(nestedNotes.prefix(3)) { nestedNote in
                QuoteCard(store: store, fontSize: fontSize, note: nestedNote, depth: depth + 1)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(.secondary.opacity(0.35), lineWidth: 1)
        }
    }
}
