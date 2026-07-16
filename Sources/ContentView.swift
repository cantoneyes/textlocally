import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Bindable var store: MarkdownStore
    @Bindable var settings: AppSettings

    @State private var draftTitle = ""
    @State private var draftBody = ""
    @State private var newTopicName = ""
    @State private var isShowingNewTopic = false
    @State private var isShowingReferences = false
    @State private var isShowingImportTopic = false
    @State private var isSidebarVisible = true
    @State private var isPreviewVisible = true
    @State private var quotedNote: Note?
    @State private var notePendingDeletion: Note?
    @State private var topicPendingDeletion: Topic?
    @State private var importSourceURL: URL?
    @State private var statusMessage = ""

    private var l10n: L10n {
        L10n(language: settings.language)
    }

    private var bodyCount: Int {
        TextMetrics.visibleCount(draftBody)
    }

    private var canSave: Bool {
        !draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !draftBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && bodyCount <= TextMetrics.bodyLimit
    }

    private var isDraftEmpty: Bool {
        draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && draftBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var previewTitle: String {
        isDraftEmpty ? (store.selectedNote?.title ?? "") : draftTitle
    }

    private var previewBody: String {
        isDraftEmpty ? (store.selectedNote?.body ?? "") : draftBody
    }

    private var previewDate: String {
        isDraftEmpty ? (store.selectedNote?.displayDate ?? "") : ""
    }

    private var previewPath: String {
        isDraftEmpty ? (store.selectedNote?.url.path ?? "") : ""
    }

    var body: some View {
        GeometryReader { proxy in
            content(width: proxy.size.width)
        }
    }

    private func content(width: CGFloat) -> some View {
        let shouldShowPreview = isPreviewVisible && width >= 860
        let shouldShowSidebar = isSidebarVisible && width >= 720

        return HSplitView {
            if shouldShowSidebar {
                SidebarView(
                    store: store,
                    l10n: l10n,
                    isShowingNewTopic: $isShowingNewTopic,
                    onSelectNote: loadNote,
                    onDeleteNote: requestDelete,
                    onDeleteTopic: requestDelete,
                    onChooseTopicFolder: chooseFolderForTopic
                )
                .frame(minWidth: 150, idealWidth: 240, maxWidth: 340)
            }

            VStack(spacing: 0) {
                HeaderView(
                    store: store,
                    settings: settings,
                    l10n: l10n,
                    isSidebarVisible: $isSidebarVisible,
                    isPreviewVisible: $isPreviewVisible,
                    onChooseRootFolder: chooseRootFolder,
                    onImportMarkdown: chooseMarkdownToImport
                )

                Divider()

                HSplitView {
                    ComposerView(
                        store: store,
                        settings: settings,
                        l10n: l10n,
                        draftTitle: $draftTitle,
                        draftBody: $draftBody,
                        statusMessage: statusMessage,
                        isShowingReferences: $isShowingReferences,
                        onNewNote: newNote,
                        onDeleteNote: {
                            if let note = store.selectedNote {
                                requestDelete(note)
                            }
                        },
                        onSave: saveDraft
                    )
                    .frame(minWidth: 260)

                    if shouldShowPreview {
                        PreviewView(
                            store: store,
                            settings: settings,
                            title: previewTitle,
                            bodyText: previewBody,
                            dateText: previewDate,
                            pathText: previewPath,
                            l10n: l10n,
                            quotedNote: quotedNote,
                            onReferenceSelected: { note in
                                quotedNote = note
                            }
                        )
                            .frame(minWidth: 170, idealWidth: 320)
                    }
                }
            }
            .frame(minWidth: 360)
        }
        .sheet(isPresented: $isShowingNewTopic) {
            NewTopicSheet(
                l10n: l10n,
                topicName: $newTopicName,
                onCancel: {
                    newTopicName = ""
                    isShowingNewTopic = false
                },
                onCreate: createTopic
            )
        }
        .sheet(isPresented: $isShowingReferences) {
            ReferenceSheet(
                notes: store.notes,
                l10n: l10n,
                onCancel: { isShowingReferences = false },
                onSelect: insertReference
            )
        }
        .sheet(isPresented: $isShowingImportTopic) {
            ImportTopicSheet(
                topics: store.topics,
                selectedTopicName: store.selectedTopicName ?? store.topics.first?.name ?? "",
                l10n: l10n,
                onCancel: {
                    importSourceURL = nil
                    isShowingImportTopic = false
                },
                onImport: importMarkdown
            )
        }
        .alert(
            l10n.text(.appName),
            isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )
        ) {
            Button("OK") {
                store.errorMessage = nil
            }
        } message: {
            Text(store.errorMessage ?? "")
        }
        .alert(
            l10n.text(.deleteNote),
            isPresented: Binding(
                get: { notePendingDeletion != nil },
                set: { if !$0 { notePendingDeletion = nil } }
            )
        ) {
            Button(l10n.text(.cancel), role: .cancel) {
                notePendingDeletion = nil
            }
            Button(l10n.text(.delete), role: .destructive) {
                deletePendingNote()
            }
        } message: {
            Text(deleteMessage)
        }
        .alert(
            l10n.text(.deleteTopic),
            isPresented: Binding(
                get: { topicPendingDeletion != nil },
                set: { if !$0 { topicPendingDeletion = nil } }
            )
        ) {
            Button(l10n.text(.cancel), role: .cancel) {
                topicPendingDeletion = nil
            }
            Button(l10n.text(.delete), role: .destructive) {
                deletePendingTopic()
            }
        } message: {
            Text(deleteTopicMessage)
        }
        .environment(\.openURL, OpenURLAction { url in
            guard url.scheme == "localmd",
                  url.host == "note",
                  let id = url.pathComponents.dropFirst().first,
                  let note = store.note(for: id)
            else {
                return .systemAction
            }
            loadNote(note)
            return .handled
        })
    }

    private func saveDraft() {
        do {
            try store.saveNote(title: draftTitle, body: draftBody)
            draftTitle = ""
            draftBody = ""
            quotedNote = nil
            statusMessage = l10n.text(.saved)
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }

    private var deleteMessage: String {
        guard let notePendingDeletion else {
            return l10n.text(.deleteNoteMessage)
        }
        return "\(l10n.text(.deleteNoteMessage))\n\n\(notePendingDeletion.title)"
    }

    private var deleteTopicMessage: String {
        guard let topicPendingDeletion else {
            return l10n.text(.deleteTopicMessage)
        }
        let count = store.notes(in: topicPendingDeletion).count
        return "\(l10n.text(.deleteTopicMessage))\n\n\(topicPendingDeletion.name) · \(count) \(l10n.text(.notes))"
    }

    private func createTopic() {
        do {
            try store.createTopic(named: newTopicName)
            newTopicName = ""
            isShowingNewTopic = false
        } catch {
            store.errorMessage = error.localizedDescription
        }
    }

    private func chooseRootFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = l10n.text(.choose)
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try store.setRootFolder(url)
                draftTitle = ""
                draftBody = ""
                quotedNote = nil
                statusMessage = l10n.text(.saved)
            } catch {
                store.errorMessage = error.localizedDescription
            }
        }
    }

    private func chooseFolderForTopic(_ topic: Topic) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = l10n.text(.choose)
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try store.setTopicFolder(topic, folderURL: url)
                draftTitle = ""
                draftBody = ""
                quotedNote = nil
                statusMessage = l10n.text(.saved)
            } catch {
                store.errorMessage = error.localizedDescription
            }
        }
    }

    private func chooseMarkdownToImport() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [
            UTType(filenameExtension: "md") ?? .plainText,
            UTType(filenameExtension: "markdown") ?? .plainText,
            .plainText
        ]
        panel.prompt = l10n.text(.choose)
        if panel.runModal() == .OK, let url = panel.url {
            importSourceURL = url
            isShowingImportTopic = true
        }
    }

    private func importMarkdown(into topicName: String) {
        guard let importSourceURL else { return }
        do {
            try store.importMarkdownFile(from: importSourceURL, into: topicName)
            self.importSourceURL = nil
            isShowingImportTopic = false
            if let note = store.selectedNote {
                loadNote(note)
            }
            statusMessage = l10n.text(.imported)
        } catch {
            self.importSourceURL = nil
            isShowingImportTopic = false
            store.errorMessage = error.localizedDescription
        }
    }

    private func insertReference(_ note: Note) {
        let reference = "[[\(note.id)|\(note.title)]]"
        if draftBody.isEmpty {
            draftBody = reference
        } else {
            draftBody += " \(reference)"
        }
        isShowingReferences = false
    }

    private func newNote() {
        draftTitle = ""
        draftBody = ""
        quotedNote = nil
        statusMessage = ""
    }

    private func loadNote(_ note: Note) {
        store.selectNote(note.id)
        draftTitle = note.title
        draftBody = store.visibleReferenceBody(note.body)
        quotedNote = nil
        statusMessage = ""
    }

    private func requestDelete(_ note: Note) {
        notePendingDeletion = note
    }

    private func requestDelete(_ topic: Topic) {
        topicPendingDeletion = topic
    }

    private func deletePendingNote() {
        guard let note = notePendingDeletion else { return }
        let isDeletingSelectedNote = store.selectedNoteID == note.id
        do {
            try store.deleteNote(note)
            if isDeletingSelectedNote {
                draftTitle = ""
                draftBody = ""
            }
            quotedNote = nil
            notePendingDeletion = nil
            statusMessage = l10n.text(.deleted)
        } catch {
            notePendingDeletion = nil
            store.errorMessage = error.localizedDescription
        }
    }

    private func deletePendingTopic() {
        guard let topic = topicPendingDeletion else { return }
        let isDeletingSelectedTopic = store.selectedTopicName == topic.name
        do {
            try store.deleteTopic(topic)
            if isDeletingSelectedTopic {
                draftTitle = ""
                draftBody = ""
            }
            quotedNote = nil
            topicPendingDeletion = nil
            statusMessage = l10n.text(.deleted)
        } catch {
            topicPendingDeletion = nil
            store.errorMessage = error.localizedDescription
        }
    }
}

struct HeaderView: View {
    @Bindable var store: MarkdownStore
    @Bindable var settings: AppSettings
    let l10n: L10n
    @Binding var isSidebarVisible: Bool
    @Binding var isPreviewVisible: Bool
    let onChooseRootFolder: () -> Void
    let onImportMarkdown: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button {
                isSidebarVisible.toggle()
            } label: {
                Label(
                    l10n.text(isSidebarVisible ? .hideSidebar : .showSidebar),
                    systemImage: "sidebar.left"
                )
            }
            .labelStyle(.iconOnly)
            .help(l10n.text(isSidebarVisible ? .hideSidebar : .showSidebar))

            Text(l10n.text(.appName))
                .font(.headline.weight(.semibold))

            if let topic = store.selectedTopicName {
                Text(topic)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            SettingsStrip(settings: settings, l10n: l10n)

            Button {
                onChooseRootFolder()
            } label: {
                Label(l10n.text(.chooseLibraryFolder), systemImage: "externaldrive")
            }
            .help(l10n.text(.chooseLibraryFolder))

            Button {
                onImportMarkdown()
            } label: {
                Label(l10n.text(.importMarkdown), systemImage: "square.and.arrow.down")
            }
            .help(l10n.text(.importMarkdown))

            Button {
                isPreviewVisible.toggle()
            } label: {
                Label(
                    l10n.text(isPreviewVisible ? .hidePreview : .showPreview),
                    systemImage: isPreviewVisible ? "sidebar.right" : "sidebar.right"
                )
            }
            .labelStyle(.iconOnly)
            .help(l10n.text(isPreviewVisible ? .hidePreview : .showPreview))

            Button {
                NSWorkspace.shared.open(store.rootURL)
            } label: {
                Label(l10n.text(.openFolder), systemImage: "folder")
            }
            .help(store.rootURL.path)
        }
        .controlSize(.small)
        .padding(.horizontal, 12)
        .frame(height: 40)
    }
}

struct SidebarView: View {
    @Bindable var store: MarkdownStore
    let l10n: L10n
    @Binding var isShowingNewTopic: Bool
    let onSelectNote: (Note) -> Void
    let onDeleteNote: (Note) -> Void
    let onDeleteTopic: (Topic) -> Void
    let onChooseTopicFolder: (Topic) -> Void
    @State private var expandedTopics = Set<String>()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(l10n.text(.topics))
                    .font(.headline)
                Spacer()
                Button {
                    isShowingNewTopic = true
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.borderless)
                .help(l10n.text(.newTopic))
            }

            if store.topics.isEmpty {
                Text(l10n.text(.emptyTopic))
                    .foregroundStyle(.secondary)
            } else {
                List(selection: .constant(nil as String?)) {
                    ForEach(store.topics) { topic in
                        DisclosureGroup(
                            isExpanded: Binding(
                                get: { expandedTopics.contains(topic.name) },
                                set: { isExpanded in
                                    if isExpanded {
                                        expandedTopics.insert(topic.name)
                                        store.selectTopic(topic.name)
                                    } else {
                                        expandedTopics.remove(topic.name)
                                    }
                                }
                            )
                        ) {
                            let topicNotes = store.notes(in: topic)
                            if topicNotes.isEmpty {
                                Text(l10n.text(.emptyNotes))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .padding(.leading, 12)
                            } else {
                                ForEach(topicNotes) { note in
                                    Button {
                                        store.selectTopic(topic.name)
                                        onSelectNote(note)
                                    } label: {
                                        HStack(alignment: .top, spacing: 6) {
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(note.title)
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(1)
                                                Text(note.displayDate)
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer()
                                            if store.selectedNoteID == note.id {
                                                Image(systemName: "checkmark")
                                                    .foregroundStyle(.secondary)
                                            }
                                            Button {
                                                onDeleteNote(note)
                                            } label: {
                                                Image(systemName: "trash")
                                            }
                                            .buttonStyle(.borderless)
                                            .foregroundStyle(.secondary)
                                            .help(l10n.text(.deleteNote))
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.leading, 8)
                                }
                            }
                        } label: {
                            HStack {
                                Text(topic.name)
                                    .foregroundStyle(.primary)
                                    .fontWeight(store.selectedTopicName == topic.name ? .semibold : .regular)
                                Spacer()
                                if store.selectedTopicName == topic.name {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(.secondary)
                                }
                                Button {
                                    onChooseTopicFolder(topic)
                                } label: {
                                    Image(systemName: "folder.badge.gearshape")
                                }
                                .buttonStyle(.borderless)
                                .foregroundStyle(.secondary)
                                .help(l10n.text(.chooseTopicFolder))
                                Button {
                                    onDeleteTopic(topic)
                                } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                                .foregroundStyle(.secondary)
                                .help(l10n.text(.deleteTopic))
                            }
                            .contentShape(Rectangle())
                        }
                    }
                }
                .onAppear {
                    if let selected = store.selectedTopicName {
                        expandedTopics.insert(selected)
                    }
                }
            }
        }
        .padding(16)
    }
}

struct ComposerView: View {
    @Bindable var store: MarkdownStore
    @Bindable var settings: AppSettings
    let l10n: L10n
    @Binding var draftTitle: String
    @Binding var draftBody: String
    let statusMessage: String
    @Binding var isShowingReferences: Bool
    let onNewNote: () -> Void
    let onDeleteNote: () -> Void
    let onSave: () -> Void

    private var bodyCount: Int {
        TextMetrics.visibleCount(draftBody)
    }

    private var canSave: Bool {
        !draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !draftBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && bodyCount <= TextMetrics.bodyLimit
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(l10n.text(.title))
                    .font(.headline)
                Spacer()
                Button {
                    onNewNote()
                } label: {
                    Label(l10n.text(.newNote), systemImage: "square.and.pencil")
                }
                Button {
                    isShowingReferences = true
                } label: {
                    Label(l10n.text(.insertReference), systemImage: "link")
                }
                .disabled(store.notes.isEmpty)
                Button {
                    onDeleteNote()
                } label: {
                    Label(l10n.text(.deleteNote), systemImage: "trash")
                }
                .disabled(store.selectedNote == nil)
            }

            TextField(l10n.text(.titlePlaceholder), text: $draftTitle)
                .textFieldStyle(.roundedBorder)
                .font(settings.editorFont.font(size: settings.editorFontSize))

            Text(l10n.text(.body))
                .font(.headline)

            ZStack(alignment: .topLeading) {
                TextEditor(text: $draftBody)
                    .font(settings.editorFont.font(size: settings.editorFontSize))
                    .scrollContentBackground(.hidden)
                    .padding(10)

                if draftBody.isEmpty {
                    Text(l10n.text(.bodyPlaceholder))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 18)
                        .allowsHitTesting(false)
                }
            }
            .background(.background)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .stroke(bodyCount > TextMetrics.bodyLimit ? .red : .secondary.opacity(0.35), lineWidth: 1)
            }

            HStack {
                Text("\(bodyCount) / \(TextMetrics.bodyLimit)")
                    .foregroundStyle(bodyCount > TextMetrics.bodyLimit ? .red : .secondary)
                    .font(.headline.monospacedDigit())

                if bodyCount > TextMetrics.bodyLimit {
                    Text(l10n.text(.overLimit))
                        .foregroundStyle(.red)
                } else if !statusMessage.isEmpty {
                    Text(statusMessage)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    onSave()
                } label: {
                    Label(l10n.text(.save), systemImage: "tray.and.arrow.down")
                        .frame(minWidth: 110)
                }
                .keyboardShortcut(.return, modifiers: [.command])
                .disabled(!canSave)
            }
        }
        .padding(20)
    }
}

struct PreviewView: View {
    @Bindable var store: MarkdownStore
    @Bindable var settings: AppSettings
    let title: String
    let bodyText: String
    let dateText: String
    let pathText: String
    let l10n: L10n
    let quotedNote: Note?
    let onReferenceSelected: (Note) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(l10n.text(.preview))
                .font(.headline)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if !title.isEmpty || !bodyText.isEmpty {
                        Text(title)
                            .font(.title3.weight(.semibold))
                        if !dateText.isEmpty {
                            Text(dateText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Divider()
                        MarkdownPreview(
                            store: store,
                            fontSize: settings.editorFontSize,
                            markdown: bodyText,
                            onReferenceSelected: onReferenceSelected
                        )
                        if let quotedNote {
                            QuoteCard(store: store, fontSize: settings.editorFontSize, note: quotedNote)
                        }
                        if !pathText.isEmpty {
                            Text(pathText)
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                                .lineLimit(3)
                        }
                    } else {
                        Text(l10n.text(.emptyNotes))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(20)
    }
}
