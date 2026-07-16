import Foundation
import SwiftUI

struct Topic: Identifiable, Hashable {
    let name: String
    let url: URL

    var id: String { url.path }
}

struct Note: Identifiable, Hashable {
    let id: String
    var title: String
    var topic: String
    var body: String
    var created: Date
    var url: URL

    var displayDate: String {
        Formatters.displayDate.string(from: created)
    }
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case chinese
    case english

    var id: String { rawValue }
}

enum AppTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system:
            nil
        case .light:
            .light
        case .dark:
            .dark
        }
    }
}

enum EditorFont: String, CaseIterable, Identifiable {
    case system
    case monospaced
    case serif

    var id: String { rawValue }

    func font(size: Double) -> Font {
        switch self {
        case .system:
            .system(size: size)
        case .monospaced:
            .system(size: size, design: .monospaced)
        case .serif:
            .system(size: size, design: .serif)
        }
    }
}

enum Formatters {
    static let filenameDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter
    }()

    static let folderYear: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy"
        return formatter
    }()

    static let folderMonth: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "MM"
        return formatter
    }()

    static let metadataDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    static let displayDate: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter
    }()
}

enum TextMetrics {
    static let bodyLimit = 150

    static func visibleCount(_ markdown: String) -> Int {
        visibleText(markdown).count
    }

    static func visibleText(_ markdown: String) -> String {
        var text = markdown

        text = text.replacingOccurrences(
            of: #"\[\[[^\]|]+\|([^\]]+)\]\]"#,
            with: "$1",
            options: .regularExpression
        )
        text = text.replacingOccurrences(
            of: #"\[\[([^\]]+)\]\]"#,
            with: "$1",
            options: .regularExpression
        )
        text = text.replacingOccurrences(
            of: #"\[([^\]]+)\]\([^\)]+\)"#,
            with: "$1",
            options: .regularExpression
        )

        let markdownMarkers = ["**", "__", "~~", "`", "*", "_", "#", ">"]
        for marker in markdownMarkers {
            text = text.replacingOccurrences(of: marker, with: "")
        }

        text = text.replacingOccurrences(
            of: #"(?m)^\s*[-+]\s+"#,
            with: "",
            options: .regularExpression
        )
        text = text.replacingOccurrences(
            of: #"(?m)^\s*\d+\.\s+"#,
            with: "",
            options: .regularExpression
        )

        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
