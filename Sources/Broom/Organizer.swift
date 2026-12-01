import Foundation

/// Where a file goes when Broom tidies a folder.
enum Category: String, CaseIterable, Identifiable, Sendable {
    case screenshots, images, videos, audio, documents, spreadsheets, presentations,
         archives, installers, code, folders, other

    var id: String { rawValue }

    /// First of the user's languages that Broom has names for (e.g. ["kk-KZ", "ru-KZ"] -> Russian).
    static let russian = Bundle.preferredLocalizations(from: ["en", "ru"], forPreferences: Locale.preferredLanguages).first == "ru"

    /// Folder name inside the tidy folder, in the user's language.
    var folderName: String { folderName(russian: Self.russian) }

    func folderName(russian: Bool) -> String {
        switch self {
        case .screenshots: return russian ? "Скриншоты" : "Screenshots"
        case .images: return russian ? "Изображения" : "Images"
        case .videos: return russian ? "Видео" : "Videos"
        case .audio: return russian ? "Аудио" : "Audio"
        case .documents: return russian ? "Документы" : "Documents"
        case .spreadsheets: return russian ? "Таблицы" : "Spreadsheets"
        case .presentations: return russian ? "Презентации" : "Presentations"
        case .archives: return russian ? "Архивы" : "Archives"
        case .installers: return russian ? "Установщики" : "Installers"
        case .code: return russian ? "Код" : "Code"
        case .folders: return russian ? "Папки" : "Folders"
        case .other: return russian ? "Другое" : "Other"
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

/// A folder Broom leaves where it is, even with "Also move folders" on.
struct KeptFolder: Identifiable, Hashable, Sendable {
    enum Reason: String, Sendable {
        case codeProject = "code project"
        case broomFolder = "Broom's own folder"
    }
    let id = UUID()
    let url: URL
    let reason: Reason
}

enum Organizer {
    /// The one folder everything gets collected into, e.g. ~/Desktop/Разобрано
    static var tidyFolderName: String {
        Category.russian ? "Разобрано" : "Tidied"
    }

    /// Every name Broom ever gives its own folders, in both languages. Moving these would nest
    /// Broom's folders inside each other (e.g. Tidied/Folders/Documents).
    static let ownFolderNames: Set<String> = Set(
        ["Разобрано", "Tidied"] + Category.allCases.flatMap { [$0.folderName(russian: true), $0.folderName(russian: false)] }
    )

    /// Files that mark a folder as a code project. Moving a project breaks its paths, builds and git setup.
    static let projectMarkers: Set<String> = [
        ".git", ".hg", ".svn", "package.json", "Package.swift", "Cargo.toml", "go.mod", "pyproject.toml",
        "requirements.txt", "setup.py", "Pipfile", "Gemfile", "pom.xml", "build.gradle", "build.gradle.kts",
        "pubspec.yaml", "composer.json", "CMakeLists.txt", "Makefile", "node_modules", ".venv", "venv",
    ]
    static let projectSuffixes = [".xcodeproj", ".xcworkspace", ".sln", ".csproj"]

    /// Why a folder must stay put, or nil if it can be moved.
    static func keepReason(for folderURL: URL) -> KeptFolder.Reason? {
        if ownFolderNames.contains(folderURL.lastPathComponent) { return .broomFolder }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folderURL.path)) ?? []
        let isProject = names.contains { name in
            projectMarkers.contains(name) || projectSuffixes.contains { name.hasSuffix($0) }
        }
        return isProject ? .codeProject : nil
    }

    /// When an item was last "touched": put into this folder or edited, whichever is later.
    /// A file downloaded yesterday counts as new even if it was created years ago.
    static func idleSince(_ values: URLResourceValues?) -> Date {
        [values?.addedToDirectoryDate, values?.contentModificationDate].compactMap { $0 }.max() ?? .distantPast
    }

    /// Files still downloading or being written — never touch these.
    private static let inProgressExtensions: Set<String> = ["crdownload", "download", "part", "partial", "tmp", "opdownload"]

    /// What tidying `folder` would do. Read-only.
    static func plan(folder: URL, includeFolders: Bool) -> [PlannedMove] {
        survey(folder: folder, includeFolders: includeFolders).moves
    }

    /// The plan, plus the folders that stay put and why (only listed when folders are being moved).
    /// `olderThan` limits it to items left untouched for at least that long (used by auto-tidy).
    static func survey(folder: URL, includeFolders: Bool, olderThan: TimeInterval? = nil,
                       now: Date = Date()) -> (moves: [PlannedMove], kept: [KeptFolder]) {
        var kept: [KeptFolder] = []
        let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey, .contentModificationDateKey, .isAliasFileKey,
                                      .isSymbolicLinkKey, .addedToDirectoryDateKey]
        let items = (try? FileManager.default.contentsOfDirectory(
            at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]
        )) ?? []

        let moves = items.compactMap { url -> PlannedMove? in
            let name = url.lastPathComponent
            guard !["Разобрано", "Tidied"].contains(name),
                  !inProgressExtensions.contains(url.pathExtension.lowercased()) else { return nil }
            let values = try? url.resourceValues(forKeys: Set(keys))
            // Leave shortcuts and very fresh files (likely still being saved) alone.
            if values?.isAliasFile == true || values?.isSymbolicLink == true { return nil }
            if let modified = values?.contentModificationDate, now.timeIntervalSince(modified) < 30 { return nil }
            if let olderThan, now.timeIntervalSince(idleSince(values)) < olderThan { return nil }

            if values?.isDirectory == true {
                if values?.isPackage == true { return nil } // .app bundles and similar
                guard includeFolders else { return nil }
                if let reason = keepReason(for: url) {
                    kept.append(KeptFolder(url: url, reason: reason))
                    return nil
                }
                return PlannedMove(url: url, category: .folders)
            }
            return PlannedMove(url: url, category: Category.forFile(url))
        }
        .sorted { $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending }
        return (moves, kept.sorted { $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending })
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
