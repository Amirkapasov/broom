import Foundation

enum Screenshots {
    /// Where macOS saves screenshots (System default is the Desktop).
    static var folder: URL {
        if let path = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location") {
            let expanded = (path as NSString).expandingTildeInPath
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: expanded, isDirectory: &isDir), isDir.boolValue {
                return URL(fileURLWithPath: expanded, isDirectory: true)
            }
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop", isDirectory: true)
    }

    /// Default screenshot name prefixes in common macOS languages and popular tools.
    private static let defaultPrefixes = [
        "Screenshot ", "Screen Shot ", "Снимок экрана ", "Знімок екрана ", "Bildschirmfoto ",
        "Capture d’écran ", "Captura de pantalla ", "Captura de Tela ", "Schermata ", "Istantanea schermo ",
        "Ekran Resmi ", "Ekran Görüntüsü ", "Zrzut ekranu ", "截屏", "スクリーンショット ", "스크린샷 ",
        "CleanShot ",
    ]

    private static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "heic", "tiff"]

    /// True for images that still have the default, meaningless screenshot name.
    static func needsName(_ url: URL) -> Bool {
        guard !url.lastPathComponent.hasPrefix("."),
              imageExtensions.contains(url.pathExtension.lowercased()) else { return false }
        // macOS puts non-breaking spaces in screenshot names (e.g. "Снимок экрана\u{00A0}— 2026…"),
        // so normalize every kind of space before comparing.
        let name = url.lastPathComponent
            .precomposedStringWithCanonicalMapping
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\u{202F}", with: " ")
            .replacingOccurrences(of: "\u{2009}", with: " ")
        return defaultPrefixes.contains { name.hasPrefix($0) }
    }

    /// Any screenshot, renamed or not: default name, or macOS's "is screen capture" tag.
    static func isScreenshot(_ url: URL) -> Bool {
        if needsName(url) { return true }
        guard imageExtensions.contains(url.pathExtension.lowercased()) else { return false }
        return getxattr(url.path, "com.apple.metadata:kMDItemIsScreenCapture", nil, 0, 0, 0) > 0
    }

    static func list(in folder: URL) -> [URL] {
        let items = (try? FileManager.default.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: [.creationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        return items.filter(needsName).sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    static func creationDate(of url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? Date()
    }
}

/// Calls back (debounced) whenever the contents of a folder change.
final class FolderWatcher {
    private var source: DispatchSourceFileSystemObject?
    private var pending: DispatchWorkItem?

    init?(folder: URL, onChange: @escaping () -> Void) {
        let fd = open(folder.path, O_EVTONLY)
        guard fd >= 0 else { return nil }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in
            // Screenshots are written in steps; wait a moment for the file to settle.
            self?.pending?.cancel()
            let work = DispatchWorkItem(block: onChange)
            self?.pending = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: work)
        }
        source.setCancelHandler { close(fd) }
        source.resume()
        self.source = source
    }

    deinit { source?.cancel() }
}
