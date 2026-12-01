import Foundation

/// Where a file goes when Broom tidies a folder.
enum Category: String, CaseIterable, Identifiable, Sendable {
    case screenshots, images, videos, audio, documents, spreadsheets, presentations,
         archives, installers, code, folders, other

    var id: String { rawValue }

    /// First of the user's languages that Broom has names for (e.g. ["kk-KZ", "ru-KZ"] -> Russian).
    static let russian = Bundle.preferredLocalizations(from: ["en", "ru"], forPreferences: Locale.preferredLanguages).first == "ru"

    /// Folder name inside the tidy folder, in the user's language.
    var folderName: String {
        switch self {
        case .screenshots: return Self.russian ? "Скриншоты" : "Screenshots"
        case .images: return Self.russian ? "Изображения" : "Images"
        case .videos: return Self.russian ? "Видео" : "Videos"
        case .audio: return Self.russian ? "Аудио" : "Audio"
        case .documents: return Self.russian ? "Документы" : "Documents"
        case .spreadsheets: return Self.russian ? "Таблицы" : "Spreadsheets"
        case .presentations: return Self.russian ? "Презентации" : "Presentations"
        case .archives: return Self.russian ? "Архивы" : "Archives"
        case .installers: return Self.russian ? "Установщики" : "Installers"
        case .code: return Self.russian ? "Код" : "Code"
        case .folders: return Self.russian ? "Папки" : "Folders"
        case .other: return Self.russian ? "Другое" : "Other"
        }
    }

    var symbol: String {
        switch self {
        case .screenshots: return "camera.viewfinder"
        case .images: return "photo"
        case .videos: return "film"
        case .audio: return "music.note"
        case .documents: return "doc.text"
        case .spreadsheets: return "tablecells"
        case .presentations: return "rectangle.on.rectangle"
        case .archives: return "archivebox"
        case .installers: return "shippingbox"
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .folders: return "folder"
        case .other: return "questionmark.folder"
        }
    }

    private static let extensions: [Category: Set<String>] = [
        .images: ["png", "jpg", "jpeg", "heic", "heif", "gif", "webp", "tiff", "tif", "bmp", "svg", "raw", "psd", "ai", "fig", "sketch", "ico", "icns"],
        .videos: ["mp4", "mov", "m4v", "avi", "mkv", "webm", "wmv", "flv"],
        .audio: ["mp3", "wav", "m4a", "aac", "flac", "ogg", "aiff", "aif", "opus"],
        .documents: ["pdf", "doc", "docx", "pages", "txt", "rtf", "md", "odt", "epub", "djvu"],
        .spreadsheets: ["xls", "xlsx", "csv", "numbers", "ods", "tsv"],
        .presentations: ["ppt", "pptx", "key", "odp"],
        .archives: ["zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "xz"],
        .installers: ["dmg", "pkg", "mpkg", "iso", "exe", "msi"],
        .code: ["py", "js", "ts", "tsx", "jsx", "html", "css", "json", "swift", "java", "kt", "c", "cpp", "h", "go", "rs", "rb", "php", "sh", "sql", "yml", "yaml", "ipynb", "xml"],
    ]

    static func forFile(_ url: URL) -> Category {
        if Screenshots.isScreenshot(url) { return .screenshots }
        let ext = url.pathExtension.lowercased()
        return extensions.first { $0.value.contains(ext) }?.key ?? .other
    }
}

struct PlannedMove: Identifiable, Hashable, Sendable {
    let id = UUID()
    let url: URL
    let category: Category
}

enum Organizer {
    /// The one folder everything gets collected into, e.g. ~/Desktop/Разобрано
    static var tidyFolderName: String {
        Category.russian ? "Разобрано" : "Tidied"
    }

    /// Files still downloading or being written — never touch these.
    private static let inProgressExtensions: Set<String> = ["crdownload", "download", "part", "partial", "tmp", "opdownload"]

    /// What tidying `folder` would do. Read-only.
    static func plan(folder: URL, includeFolders: Bool) -> [PlannedMove] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey, .contentModificationDateKey, .isAliasFileKey, .isSymbolicLinkKey]
        let items = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]
        )) ?? []

        return items.compactMap { url -> PlannedMove? in
            let name = url.lastPathComponent
            guard name != tidyFolderName,
                  !inProgressExtensions.contains(url.pathExtension.lowercased()) else { return nil }
            let values = try? url.resourceValues(forKeys: Set(keys))
            // Leave shortcuts and very fresh files (likely still being saved) alone.
            if values?.isAliasFile == true || values?.isSymbolicLink == true { return nil }
            if let modified = values?.contentModificationDate, Date().timeIntervalSince(modified) < 30 { return nil }

            if values?.isDirectory == true {
                if values?.isPackage == true { return nil } // .app bundles and similar
                return includeFolders ? PlannedMove(url: url, category: .folders) : nil
            }
            return PlannedMove(url: url, category: Category.forFile(url))
        }
        .sorted { $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending }
    }

    /// Moves files into `<folder>/<tidy folder>/<category>/`. Returns records for undo.
    /// Keeps going if one file fails; failures are reported through `errors`.
    static func apply(_ moves: [PlannedMove], in folder: URL) -> (records: [RenameRecord], errors: [String]) {
        let root = folder.appendingPathComponent(tidyFolderName, isDirectory: true)
        var records: [RenameRecord] = []
        var errors: [String] = []
        for move in moves {
            let destination = root.appendingPathComponent(move.category.folderName, isDirectory: true)
            do {
                records.append(try Renamer.move(move.url, into: destination))
            } catch {
                errors.append("\(move.url.lastPathComponent): \(error.localizedDescription)")
            }
        }
        return (records, errors)
    }

    /// After an undo, remove category folders (and the tidy folder) that ended up empty.
    static func removeEmptyFolders(around records: [RenameRecord]) {
        let categoryFolders = Set(records.map { $0.to.deletingLastPathComponent() })
        let roots = Set(categoryFolders.map { $0.deletingLastPathComponent() })
        // Only ever delete folders Broom itself creates, never anything else that happens to be empty.
        let ownNames = Set(Category.allCases.map(\.folderName) + [tidyFolderName])
        for dir in categoryFolders.union(roots).sorted(by: { $0.path.count > $1.path.count }) {
            guard ownNames.contains(dir.lastPathComponent) else { continue }
            let contents = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? ["x"]
            if contents.allSatisfy({ $0 == ".DS_Store" }) {
                try? FileManager.default.removeItem(at: dir)
            }
        }
    }
}
