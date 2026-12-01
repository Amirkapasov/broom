import Foundation

struct RenameRecord: Codable, Identifiable, Hashable {
    var id = UUID()
    var from: URL
    var to: URL
    var date: Date
    /// Records made by one click share a batch, so "Undo" can put them all back together.
    var batch: UUID?
}

enum Renamer {
    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    /// "apple-icloud-invoice" + Screenshot … .png -> "apple-icloud-invoice-2026-12-02.png"
    static func fileName(slug: String, for url: URL) -> String {
        let date = dateFormatter.string(from: Screenshots.creationDate(of: url))
        let base = slug.isEmpty ? "screenshot" : slug
        return "\(base)-\(date).\(url.pathExtension.lowercased())"
    }

    /// Renames in place, adding -2, -3… if the name is taken. Returns the record for undo.
    static func rename(_ url: URL, to fileName: String) throws -> RenameRecord {
        try place(url, in: url.deletingLastPathComponent(), as: fileName)
    }

    /// Moves a file or folder into `folder` (created if needed), keeping its name. Returns the record for undo.
    static func move(_ url: URL, into folder: URL) throws -> RenameRecord {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return try place(url, in: folder, as: url.lastPathComponent)
    }

    private static func place(_ url: URL, in folder: URL, as fileName: String) throws -> RenameRecord {
        let cleanName = fileName.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
        let base = (cleanName as NSString).deletingPathExtension
        let ext = (cleanName as NSString).pathExtension
        var target = folder.appendingPathComponent(cleanName)
        var n = 2
        while FileManager.default.fileExists(atPath: target.path) {
            target = folder.appendingPathComponent("\(base)-\(n)" + (ext.isEmpty ? "" : ".\(ext)"))
            n += 1
        }
        try FileManager.default.moveItem(at: url, to: target)
        return RenameRecord(from: url, to: target, date: Date())
    }

    /// Puts the file back under its original name (if that name is still free).
    static func undo(_ record: RenameRecord) throws {
        guard FileManager.default.fileExists(atPath: record.to.path) else {
            throw CocoaError(.fileNoSuchFile)
        }
        guard !FileManager.default.fileExists(atPath: record.from.path) else {
            throw CocoaError(.fileWriteFileExists)
        }
        try FileManager.default.moveItem(at: record.to, to: record.from)
    }
}

/// Rename history, saved to ~/Library/Application Support/Broom/history.json
enum HistoryStore {
    private static var url: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Broom", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("history.json")
    }

    static func load() -> [RenameRecord] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([RenameRecord].self, from: data)) ?? []
    }

    static func save(_ records: [RenameRecord]) {
        if let data = try? JSONEncoder().encode(Array(records.prefix(500))) {
            try? data.write(to: url, options: .atomic)
        }
    }
}
