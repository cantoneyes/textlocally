import SwiftUI

struct SettingsStrip: View {
    @Bindable var settings: AppSettings
    let l10n: L10n

    var body: some View {
        HStack(spacing: 6) {
            Picker(l10n.text(.language), selection: $settings.language) {
                ForEach(AppLanguage.allCases) { language in
                    Text(l10n.label(for: language)).tag(language)
                }
            }
            .frame(width: 94)

            Picker(l10n.text(.theme), selection: $settings.theme) {
                ForEach(AppTheme.allCases) { theme in
                    Text(l10n.label(for: theme)).tag(theme)
                }
            }
            .frame(width: 86)

            Picker(l10n.text(.editorFont), selection: $settings.editorFont) {
                ForEach(EditorFont.allCases) { font in
                    Text(l10n.label(for: font)).tag(font)
                }
            }
            .frame(width: 94)

            Stepper(
                value: $settings.editorFontSize,
                in: 11...32,
                step: 1
            ) {
                Text("\(Int(settings.editorFontSize))")
                    .font(.body.monospacedDigit())
                    .frame(width: 26, alignment: .trailing)
            }
            .help(l10n.text(.editorFontSize))
        }
        .labelsHidden()
        .controlSize(.small)
    }
}

struct NewTopicSheet: View {
    let l10n: L10n
    @Binding var topicName: String
    let onCancel: () -> Void
    let onCreate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(l10n.text(.newTopic))
                .font(.title3.weight(.semibold))

            TextField(l10n.text(.topicName), text: $topicName)
                .textFieldStyle(.roundedBorder)
                .frame(width: 320)

            HStack {
                Spacer()
                Button(l10n.text(.cancel), action: onCancel)
                Button(l10n.text(.create), action: onCreate)
                    .keyboardShortcut(.return, modifiers: [])
                    .disabled(topicName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(22)
    }
}

struct ReferenceSheet: View {
    let notes: [Note]
    let l10n: L10n
    let onCancel: () -> Void
    let onSelect: (Note) -> Void

    @State private var query = ""

    private var filteredNotes: [Note] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return notes }
        return notes.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed)
                || $0.topic.localizedCaseInsensitiveContains(trimmed)
                || $0.body.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(l10n.text(.insertReference))
                .font(.title3.weight(.semibold))

            TextField("Search", text: $query)
                .textFieldStyle(.roundedBorder)
                .frame(width: 460)

            List(filteredNotes) { note in
                Button {
                    onSelect(note)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(note.title)
                            .font(.headline)
                        Text("\(note.topic) · \(note.displayDate)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .frame(width: 460, height: 320)

            HStack {
                Spacer()
                Button(l10n.text(.cancel), action: onCancel)
            }
        }
        .padding(22)
    }
}

struct ImportTopicSheet: View {
    let topics: [Topic]
    @State var selectedTopicName: String
    let l10n: L10n
    let onCancel: () -> Void
    let onImport: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(l10n.text(.importMarkdown))
                .font(.title3.weight(.semibold))

            Picker(l10n.text(.topicName), selection: $selectedTopicName) {
                ForEach(topics) { topic in
                    Text(topic.name).tag(topic.name)
                }
            }
            .frame(width: 360)

            HStack {
                Spacer()
                Button(l10n.text(.cancel), action: onCancel)
                Button(l10n.text(.importAction)) {
                    onImport(selectedTopicName)
                }
                .keyboardShortcut(.return, modifiers: [])
                .disabled(selectedTopicName.isEmpty)
            }
        }
        .padding(22)
    }
}
