import Foundation
import Observation

@Observable
final class AppSettings {
    var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: Keys.language) }
    }

    var theme: AppTheme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: Keys.theme) }
    }

    var editorFont: EditorFont {
        didSet { UserDefaults.standard.set(editorFont.rawValue, forKey: Keys.editorFont) }
    }

    var editorFontSize: Double {
        didSet { UserDefaults.standard.set(editorFontSize, forKey: Keys.editorFontSize) }
    }

    init() {
        let defaults = UserDefaults.standard
        language = AppLanguage(rawValue: defaults.string(forKey: Keys.language) ?? "") ?? .system
        theme = AppTheme(rawValue: defaults.string(forKey: Keys.theme) ?? "") ?? .system
        editorFont = EditorFont(rawValue: defaults.string(forKey: Keys.editorFont) ?? "") ?? .system
        let savedSize = defaults.double(forKey: Keys.editorFontSize)
        editorFontSize = savedSize == 0 ? 16 : savedSize
    }

    func zoomIn() {
        editorFontSize = min(32, editorFontSize + 1)
    }

    func zoomOut() {
        editorFontSize = max(11, editorFontSize - 1)
    }

    func resetZoom() {
        editorFontSize = 16
    }

    private enum Keys {
        static let language = "language"
        static let theme = "theme"
        static let editorFont = "editorFont"
        static let editorFontSize = "editorFontSize"
    }
}

struct L10n {
    let language: AppLanguage

    var isChinese: Bool {
        switch language {
        case .chinese:
            true
        case .english:
            false
        case .system:
            Locale.preferredLanguages.first?.hasPrefix("zh") == true
        }
    }

    func text(_ key: Key) -> String {
        isChinese ? key.zh : key.en
    }

    struct Key {
        let zh: String
        let en: String
    }

    static let appName = Key(zh: "textlocally", en: "textlocally")
    static let topics = Key(zh: "主题", en: "Topics")
    static let notes = Key(zh: "短文", en: "Notes")
    static let newTopic = Key(zh: "新建主题", en: "New Topic")
    static let newNote = Key(zh: "新建短文", en: "New Note")
    static let topicName = Key(zh: "主题名称", en: "Topic Name")
    static let create = Key(zh: "创建", en: "Create")
    static let cancel = Key(zh: "取消", en: "Cancel")
    static let choose = Key(zh: "选择", en: "Choose")
    static let delete = Key(zh: "删除", en: "Delete")
    static let deleteNote = Key(zh: "删除短文", en: "Delete Note")
    static let deleteNoteMessage = Key(zh: "删除后会把对应的 Markdown 文件移到废纸篓。", en: "This will move the corresponding Markdown file to Trash.")
    static let deleteTopic = Key(zh: "删除主题", en: "Delete Topic")
    static let deleteTopicMessage = Key(zh: "删除后会把整个主题文件夹移到废纸篓，里面的短文也会一起移走。", en: "This will move the whole topic folder and its notes to Trash.")
    static let title = Key(zh: "标题", en: "Title")
    static let titlePlaceholder = Key(zh: "给这条内容起一个标题", en: "Give this note a title")
    static let body = Key(zh: "正文", en: "Body")
    static let bodyPlaceholder = Key(zh: "写一条不超过 150 字的短内容", en: "Write a short note within 150 characters")
    static let save = Key(zh: "保存", en: "Save")
    static let imported = Key(zh: "已导入", en: "Imported")
    static let importAction = Key(zh: "导入", en: "Import")
    static let importMarkdown = Key(zh: "导入文件", en: "Import File")
    static let insertReference = Key(zh: "插入引用", en: "Insert Reference")
    static let settings = Key(zh: "设置", en: "Settings")
    static let language = Key(zh: "界面语言", en: "Language")
    static let theme = Key(zh: "显示模式", en: "Appearance")
    static let editorFont = Key(zh: "编辑字体", en: "Editor Font")
    static let editorFontSize = Key(zh: "字号", en: "Font Size")
    static let emptyTopic = Key(zh: "还没有主题", en: "No topics yet")
    static let emptyNotes = Key(zh: "当前主题还没有短文", en: "No notes in this topic yet")
    static let preview = Key(zh: "预览", en: "Preview")
    static let showPreview = Key(zh: "显示预览", en: "Show Preview")
    static let hidePreview = Key(zh: "隐藏预览", en: "Hide Preview")
    static let showSidebar = Key(zh: "显示目录", en: "Show Sidebar")
    static let hideSidebar = Key(zh: "隐藏目录", en: "Hide Sidebar")
    static let rootFolder = Key(zh: "存储位置", en: "Storage")
    static let chooseLibraryFolder = Key(zh: "选择短文库文件夹", en: "Choose Library Folder")
    static let chooseTopicFolder = Key(zh: "设置主题文件夹", en: "Set Topic Folder")
    static let openFolder = Key(zh: "在 Finder 中打开", en: "Open in Finder")
    static let saved = Key(zh: "已保存", en: "Saved")
    static let deleted = Key(zh: "已删除", en: "Deleted")
    static let overLimit = Key(zh: "超过 150 字，无法保存", en: "Over 150 characters; cannot save")
    static let system = Key(zh: "跟随系统", en: "System")
    static let chinese = Key(zh: "中文", en: "Chinese")
    static let english = Key(zh: "English", en: "English")
    static let light = Key(zh: "浅色", en: "Light")
    static let dark = Key(zh: "深色", en: "Dark")
    static let systemFont = Key(zh: "系统字体", en: "System")
    static let monoFont = Key(zh: "等宽字体", en: "Monospaced")
    static let serifFont = Key(zh: "衬线字体", en: "Serif")
}

extension L10n {
    func label(for language: AppLanguage) -> String {
        switch language {
        case .system:
            text(Self.system)
        case .chinese:
            text(Self.chinese)
        case .english:
            text(Self.english)
        }
    }

    func label(for theme: AppTheme) -> String {
        switch theme {
        case .system:
            text(Self.system)
        case .light:
            text(Self.light)
        case .dark:
            text(Self.dark)
        }
    }

    func label(for font: EditorFont) -> String {
        switch font {
        case .system:
            text(Self.systemFont)
        case .monospaced:
            text(Self.monoFont)
        case .serif:
            text(Self.serifFont)
        }
    }
}

extension L10n.Key {
    static let appName = L10n.appName
    static let topics = L10n.topics
    static let notes = L10n.notes
    static let newTopic = L10n.newTopic
    static let newNote = L10n.newNote
    static let topicName = L10n.topicName
    static let create = L10n.create
    static let cancel = L10n.cancel
    static let choose = L10n.choose
    static let delete = L10n.delete
    static let deleteNote = L10n.deleteNote
    static let deleteNoteMessage = L10n.deleteNoteMessage
    static let deleteTopic = L10n.deleteTopic
    static let deleteTopicMessage = L10n.deleteTopicMessage
    static let title = L10n.title
    static let titlePlaceholder = L10n.titlePlaceholder
    static let body = L10n.body
    static let bodyPlaceholder = L10n.bodyPlaceholder
    static let save = L10n.save
    static let imported = L10n.imported
    static let importAction = L10n.importAction
    static let importMarkdown = L10n.importMarkdown
    static let insertReference = L10n.insertReference
    static let settings = L10n.settings
    static let language = L10n.language
    static let theme = L10n.theme
    static let editorFont = L10n.editorFont
    static let editorFontSize = L10n.editorFontSize
    static let emptyTopic = L10n.emptyTopic
    static let emptyNotes = L10n.emptyNotes
    static let preview = L10n.preview
    static let showPreview = L10n.showPreview
    static let hidePreview = L10n.hidePreview
    static let showSidebar = L10n.showSidebar
    static let hideSidebar = L10n.hideSidebar
    static let rootFolder = L10n.rootFolder
    static let chooseLibraryFolder = L10n.chooseLibraryFolder
    static let chooseTopicFolder = L10n.chooseTopicFolder
    static let openFolder = L10n.openFolder
    static let saved = L10n.saved
    static let deleted = L10n.deleted
    static let overLimit = L10n.overLimit
    static let system = L10n.system
    static let chinese = L10n.chinese
    static let english = L10n.english
    static let light = L10n.light
    static let dark = L10n.dark
    static let systemFont = L10n.systemFont
    static let monoFont = L10n.monoFont
    static let serifFont = L10n.serifFont
}
