import AppKit
import SwiftUI

@main
struct TextLocallyApp: App {
    static let appName = "textlocally"
    static let version = "0.5"

    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var store = MarkdownStore()
    @State private var settings = AppSettings()

    var body: some Scene {
        WindowGroup {
            ContentView(store: store, settings: settings)
                .preferredColorScheme(settings.theme.colorScheme)
                .frame(minWidth: 520, minHeight: 360)
        }
        .defaultSize(width: 1180, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .appInfo) {
                Button("About textlocally") {
                    Self.showAbout()
                }
            }
            CommandGroup(replacing: .help) {
                Button("textlocally Help") {
                    Self.showHelp()
                }
            }
            CommandMenu("View") {
                Button("Zoom In") {
                    settings.zoomIn()
                }
                .keyboardShortcut("+", modifiers: [.command])

                Button("Zoom Out") {
                    settings.zoomOut()
                }
                .keyboardShortcut("-", modifiers: [.command])

                Button("Actual Size") {
                    settings.resetZoom()
                }
                .keyboardShortcut("0", modifiers: [.command])
            }
        }
    }

    private static func showAbout() {
        let alert = NSAlert()
        alert.messageText = "textlocally"
        alert.informativeText = """
        Version \(version)

        textlocally is a lightweight local-first writing and Markdown file management app for macOS.

        It stores short notes as plain Markdown files, organized by topic folders, with optional custom library and topic locations.
        """
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    private static func showHelp() {
        let alert = NSAlert()
        alert.messageText = "textlocally Help"
        alert.informativeText = """
        Create topics in the sidebar, write short notes in the editor, and save each note as a standalone Markdown file.

        Use Import File to copy .md, .markdown, or .txt files into a selected topic. Imported files may exceed the 150-character writing limit.

        Use Choose Library Folder to select the main note library. Use the folder button beside a topic to assign that topic to a custom folder.
        """
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)

        DispatchQueue.main.async {
            NSApp.windows.first?.makeKeyAndOrderFront(nil)
        }
    }
}
