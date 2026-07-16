import Foundation
import Observation

@Observable
final class MarkdownStore {
    private(set) var rootURL: URL
    private(set) var topics: [Topic] = []
    private(set) var notes: [Note] = []
    private var topicFolderOverrides: [String: String]
    var selectedTopicName: String?
    var selectedNoteID: String?
    var errorMessage: String?

    init() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
        let fallback = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        let defaultRoot = (documents ?? fallback).appending(path: "textlocally")
        let savedRoot = UserDefaults.standard.string(forKey: Keys.rootFolderPath).map(URL.init(fileURLWithPath:))
        self.rootURL = savedRoot ?? defaultRoot
        self.topicFolderOverrides = UserDefaults.standard.dictionary(forKey: Keys.topicFolderOverrides) as? [String: String] ?? [:]
        bootstrap()
    }

    var selectedTopic: Topic? {
        guard let selectedTopicName else { return topics.first }
        return topics.first { $0.name == selectedTopicName }
    }

    var visibleNotes: [Note] {
        guard let selectedTopicName else { return notes }
        return notes.filter { $0.topic == selectedTopicName }
    }

    func notes(in topic: Topic) -> [Note] {
        notes.filter { $0.topic == topic.name }
    }

    var selectedNote: Note? {
        guard let selectedNoteID else { return visibleNotes.first }
        return notes.first { $0.id == selectedNoteID }
    }

    func selectTopic(_ name: String) {
        selectedTopicName = name
        selectedNoteID = visibleNotes.first?.id
    }

    func selectNote(_ id: String) {
        selectedNoteID = id
    }

    func bootstrap() {
        do {
            try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
            reload()
            if topics.isEmpty {
                try createTopic(named: "Inbox")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func reload() {
        do {
            topics = try loadTopics()
            notes = try loadNotes()
            if selectedTopicName == nil || topics.contains(where: { $0.name == selectedTopicName }) == false {
                selectedTopicName = topics.first?.name
            }
            if selectedNoteID == nil || notes.contains(where: { $0.id == selectedNoteID }) == false {
                selectedNoteID = visibleNotes.first?.id
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func createTopic(named rawName: String) throws {
        let name = sanitizeTopic(rawName)
        guard !name.isEmpty else { return }
        let url = rootURL.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        reload()
        selectedTopicName = name
    }

    func setRootFolder(_ url: URL) throws {
        rootURL = url
        UserDefaults.standard.set(url.path, forKey: Keys.rootFolderPath)
        selectedTopicName = nil
        selectedNoteID = nil
        try FileManager.default.createDirectory(at: rootURL, withIntermediateDirectories: true)
        reload()
        if topics.isEmpty {
            try createTopic(named: "Inbox")
        }
    }

    func setTopicFolder(_ topic: Topic, folderURL: URL) throws {
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)
        topicFolderOverrides[topic.name] = folderURL.path
        saveTopicFolderOverrides()
        selectedTopicName = topic.name
        selectedNoteID = nil
        reload()
    }

    func saveNote(title rawTitle: String, body rawBody: String) throws {
        guard let topicName = selectedTopicName,
              let topic = topics.first(where: { $0.name == topicName }) ?? topics.first
        else { return }

        let title = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = normalizeReferences(in: rawBody.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !title.isEmpty, !body.isEmpty else { return }

        let now = Date()
        let id = "\(Formatters.filenameDate.string(from: now))-\(shortID())"
        let year = Formatters.folderYear.string(from: now)
        let month = Formatters.folderMonth.string(from: now)
        let folderURL = topic.url
            .appending(path: year, directoryHint: .isDirectory)
            .appending(path: month, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)

        let filename = "\(Formatters.filenameDate.string(from: now))-\(slug(title)).md"
        let noteURL = uniqueURL(in: folderURL, filename: filename)

        let markdown = """
        ---
        id: \(id)
        topic: \(topic.name)
        title: \(title)
        created: \(Formatters.metadataDate.string(from: now))
        ---

        # \(title)

        \(body)
        """

        try markdown.write(to: noteURL, atomically: true, encoding: .utf8)
        reload()
        selectedTopicName = topic.name
        selectedNoteID = id
    }

    func deleteNote(_ note: Note) throws {
        var trashedURL: NSURL?
        try FileManager.default.trashItem(at: note.url, resultingItemURL: &trashedURL)
        reload()
        if selectedTopicName == note.topic {
            selectedNoteID = visibleNotes.first?.id
        }
    }

    func deleteTopic(_ topic: Topic) throws {
        let wasSelectedTopic = selectedTopicName == topic.name
        var trashedURL: NSURL?
        try FileManager.default.trashItem(at: topic.url, resultingItemURL: &trashedURL)
        topicFolderOverrides.removeValue(forKey: topic.name)
        saveTopicFolderOverrides()
        if wasSelectedTopic {
            selectedTopicName = nil
            selectedNoteID = nil
        }
        reload()
        if topics.isEmpty {
            try createTopic(named: "Inbox")
        }
    }

    func importMarkdownFile(from sourceURL: URL, into topicName: String) throws {
        guard let topic = topics.first(where: { $0.name == topicName }) else { return }
        let content = try String(contentsOf: sourceURL, encoding: .utf8)
        let metadata = parseMetadata(content)
        let title = (metadata["title"] ?? parseTitle(content) ?? sourceURL.deletingPathExtension().lastPathComponent)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let body = parseBody(content).nilIfEmpty ?? content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !body.isEmpty else { return }

        let now = Date()
        let id = "\(Formatters.filenameDate.string(from: now))-\(shortID())"
        let folderURL = topic.url
            .appending(path: Formatters.folderYear.string(from: now), directoryHint: .isDirectory)
            .appending(path: Formatters.folderMonth.string(from: now), directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folderURL, withIntermediateDirectories: true)

        let filename = "\(Formatters.filenameDate.string(from: now))-\(slug(title)).md"
        let noteURL = uniqueURL(in: folderURL, filename: filename)
        let markdown = """
        ---
        id: \(id)
        topic: \(topic.name)
        title: \(title)
        created: \(Formatters.metadataDate.string(from: now))
        ---

        # \(title)

        \(normalizeReferences(in: body))
        """

        try markdown.write(to: noteURL, atomically: true, encoding: .utf8)
        reload()
        selectedTopicName = topic.name
        selectedNoteID = id
    }

    func note(for id: String) -> Note? {
        notes.first { $0.id == id }
    }

    func note(titled title: String) -> Note? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = normalizeTitle(trimmed)
        return notes.first {
            $0.title == trimmed
                || normalizeTitle($0.title) == normalized
                || $0.title.localizedStandardContains(trimmed)
                || trimmed.localizedStandardContains($0.title)
        }
    }

    func renderMarkdown(_ markdown: String) -> AttributedString {
        let rendered = renderReferenceLinks(in: markdown)
        return (try? AttributedString(markdown: rendered)) ?? AttributedString(TextMetrics.visibleText(rendered))
    }

    func visibleReferenceBody(_ markdown: String) -> String {
        markdown.replacingOccurrences(
            of: #"\[\[[^\]|]+\|([^\]]+)\]\]"#,
            with: "[[$1]]",
            options: .regularExpression
        )
    }

    func referencedNotes(in markdown: String) -> [Note] {
        let pattern = #"\[\[(?:([^\]|]+)\|)?([^\]]+)\]\]"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return []
        }

        let nsRange = NSRange(markdown.startIndex..<markdown.endIndex, in: markdown)
        return regex.matches(in: markdown, range: nsRange).compactMap { match in
            let id = string(from: match.range(at: 1), in: markdown)
            let title = string(from: match.range(at: 2), in: markdown)
            return id.flatMap { note(for: $0) } ?? title.flatMap { note(titled: $0) }
        }
    }

    private func loadTopics() throws -> [Topic] {
        guard FileManager.default.fileExists(atPath: rootURL.path) else { return [] }
        let rootTopics = try FileManager.default.contentsOfDirectory(
            at: rootURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )
        .filter { url in
            (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
        }
        .map { Topic(name: $0.lastPathComponent, url: $0) }

        let overrideTopics = topicFolderOverrides.compactMap { name, path -> Topic? in
            let url = URL(fileURLWithPath: path)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            return Topic(name: name, url: url)
        }

        var topicsByName: [String: Topic] = [:]
        for topic in rootTopics {
            if topicFolderOverrides[topic.name] == nil {
                topicsByName[topic.name] = topic
            }
        }
        for topic in overrideTopics {
            topicsByName[topic.name] = topic
        }
        return topicsByName.values.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func loadNotes() throws -> [Note] {
        let roots = ([rootURL] + topicFolderOverrides.values.map(URL.init(fileURLWithPath:)))
            .reduce(into: [URL]()) { result, url in
                if result.contains(where: { $0.standardizedFileURL.path == url.standardizedFileURL.path }) == false {
                    result.append(url)
                }
            }
        let fileURLs = roots.flatMap { root in
            FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles]
            )?
                .compactMap { $0 as? URL }
                .filter { $0.pathExtension.lowercased() == "md" } ?? []
        }
        .reduce(into: [URL]()) { result, url in
            if result.contains(where: { $0.standardizedFileURL.path == url.standardizedFileURL.path }) == false {
                result.append(url)
            }
        }

        return fileURLs.compactMap(parseNote).sorted { $0.created > $1.created }
    }

    private func parseNote(url: URL) -> Note? {
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let metadata = parseMetadata(content)
        let title = metadata["title"] ?? parseTitle(content) ?? url.deletingPathExtension().lastPathComponent
        let topic = metadata["topic"] ?? topicName(for: url) ?? "Inbox"
        let id = metadata["id"] ?? url.deletingPathExtension().lastPathComponent
        let created = metadata["created"].flatMap { Formatters.metadataDate.date(from: $0) }
            ?? (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate)
            ?? Date()
        let body = parseBody(content)
        return Note(id: id, title: title, topic: topic, body: body, created: created, url: url)
    }

    private func parseMetadata(_ content: String) -> [String: String] {
        guard content.hasPrefix("---\n"), let end = content.range(of: "\n---\n", range: content.index(content.startIndex, offsetBy: 4)..<content.endIndex) else {
            return [:]
        }
        let raw = content[content.index(content.startIndex, offsetBy: 4)..<end.lowerBound]
        var result: [String: String] = [:]
        for line in raw.split(separator: "\n") {
            let parts = line.split(separator: ":", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                result[parts[0].trimmingCharacters(in: .whitespaces)] = parts[1].trimmingCharacters(in: .whitespaces)
            }
        }
        return result
    }

    private func parseTitle(_ content: String) -> String? {
        content
            .split(separator: "\n")
            .first { $0.hasPrefix("# ") }
            .map { String($0.dropFirst(2)).trimmingCharacters(in: .whitespaces) }
    }

    private func parseBody(_ content: String) -> String {
        var lines = content.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        if lines.first == "---", let end = lines.dropFirst().firstIndex(of: "---") {
            lines.removeSubrange(0...end)
        }
        if let titleIndex = lines.firstIndex(where: { $0.hasPrefix("# ") }) {
            lines.remove(at: titleIndex)
        }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func topicName(for url: URL) -> String? {
        for (name, path) in topicFolderOverrides {
            let topicPath = URL(fileURLWithPath: path).standardizedFileURL.path
            if url.standardizedFileURL.path.hasPrefix(topicPath + "/") {
                return name
            }
        }
        let relativePath = url.path.replacingOccurrences(of: rootURL.path + "/", with: "")
        return relativePath.split(separator: "/").first.map(String.init)
    }

    private func sanitizeTopic(_ name: String) -> String {
        name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: CharacterSet(charactersIn: "/:*?\"<>|"))
            .joined(separator: "-")
    }

    private func slug(_ title: String) -> String {
        let cleaned = title
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .components(separatedBy: CharacterSet(charactersIn: "/:*?\"<>|#[]"))
            .joined(separator: "-")
            .replacingOccurrences(of: "\\s+", with: "-", options: .regularExpression)
        return String(cleaned.prefix(28)).trimmingCharacters(in: CharacterSet(charactersIn: "- ")).nilIfEmpty ?? "untitled"
    }

    private func shortID() -> String {
        String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(6)).lowercased()
    }

    private func normalizeTitle(_ title: String) -> String {
        title
            .lowercased()
            .components(separatedBy: .whitespacesAndNewlines)
            .joined()
    }

    private func normalizeReferences(in body: String) -> String {
        var result = body
        for note in notes {
            let shortReference = "[[\(note.title)]]"
            let stableReference = "[[\(note.id)|\(note.title)]]"
            result = result.replacingOccurrences(of: shortReference, with: stableReference)
        }
        return result
    }

    private func renderReferenceLinks(in markdown: String) -> String {
        var result = markdown
        for note in notes {
            let stableReference = "[[\(note.id)|\(note.title)]]"
            let shortReference = "[[\(note.title)]]"
            result = result.replacingOccurrences(of: stableReference, with: "[\(note.title)](localmd://note/\(note.id))")
            result = result.replacingOccurrences(of: shortReference, with: "[\(note.title)](localmd://note/\(note.id))")
        }
        result = result.replacingOccurrences(
            of: #"\[\[[^\]|]+\|([^\]]+)\]\]"#,
            with: "$1",
            options: .regularExpression
        )
        result = result.replacingOccurrences(
            of: #"\[\[([^\]]+)\]\]"#,
            with: "$1",
            options: .regularExpression
        )
        return result
    }

    private func string(from range: NSRange, in text: String) -> String? {
        guard range.location != NSNotFound, let stringRange = Range(range, in: text) else {
            return nil
        }
        return String(text[stringRange])
    }

    private func uniqueURL(in folder: URL, filename: String) -> URL {
        var candidate = folder.appending(path: filename)
        let ext = candidate.pathExtension
        let stem = candidate.deletingPathExtension().lastPathComponent
        var counter = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = folder.appending(path: "\(stem)-\(counter).\(ext)")
            counter += 1
        }
        return candidate
    }

    private func saveTopicFolderOverrides() {
        UserDefaults.standard.set(topicFolderOverrides, forKey: Keys.topicFolderOverrides)
    }

    private enum Keys {
        static let rootFolderPath = "rootFolderPath"
        static let topicFolderOverrides = "topicFolderOverrides"
    }
}

private extension String {
    var nilIfEmpty: String? {
        isEmpty ? nil : self
    }
}
