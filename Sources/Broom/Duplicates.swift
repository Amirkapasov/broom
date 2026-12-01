import Foundation
import CryptoKit

/// Files with exactly the same bytes. `keep` stays, `extras` can go to the Trash.
struct DuplicateGroup: Identifiable, Hashable, Sendable {
    let id = UUID()
    let keep: URL
    let extras: [URL]
    let size: Int64

    var wasted: Int64 { size * Int64(extras.count) }
}

enum Duplicates {
    /// Looks at the loose files in each folder, plus the files Broom itself put into its category
    /// folders. Never walks into the user's own folders (projects, code, photo libraries…) —
    /// including ones Broom moved into "Folders", since a project's copies are often intentional.
    static func scan(folders: [URL]) -> [DuplicateGroup] {
        let files = folders.flatMap(candidates(in:))

        // Same size first (cheap), then same content hash (exact).
        let bySize = Dictionary(grouping: files, by: \.size).filter { $0.key > 0 && $0.value.count > 1 }
        var groups: [DuplicateGroup] = []
        for (size, sameSize) in bySize {
            let byHash = Dictionary(grouping: sameSize.compactMap { file in hash(file.url).map { (file.url, $0) } },
                                    by: \.1)
            for (_, matches) in byHash where matches.count > 1 {
                let ranked = matches.map(\.0).sorted(by: isBetterOriginal)
                groups.append(DuplicateGroup(keep: ranked[0], extras: Array(ranked.dropFirst()), size: size))
            }
        }
        return groups.sorted { $0.wasted > $1.wasted }
    }

    private struct FileInfo { let url: URL; let size: Int64 }

    private static func candidates(in folder: URL) -> [FileInfo] {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .isSymbolicLinkKey, .isAliasFileKey]
        let fm = FileManager.default
        var urls = (try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys),
                                                 options: [.skipsHiddenFiles])) ?? []
        let tidy = folder.appendingPathComponent(Organizer.tidyFolderName, isDirectory: true)
        for category in Category.allCases where category != .folders {
            let dir = tidy.appendingPathComponent(category.folderName, isDirectory: true)
            urls += (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: Array(keys),
                                                 options: [.skipsHiddenFiles])) ?? []
        }
        return urls.compactMap { url in
            guard let v = try? url.resourceValues(forKeys: keys),
                  v.isRegularFile == true, v.isSymbolicLink != true, v.isAliasFile != true,
                  let size = v.fileSize else { return nil }
            return FileInfo(url: url, size: Int64(size))
        }
    }

    /// SHA-256 of the file, read in 1 MB chunks so big videos don't fill memory.
    static func hash(_ url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        var hasher = SHA256()
        while let chunk = try? handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// "report.pdf" beats "report (1).pdf" / "report copy.pdf" / "отчёт копия.pdf"; then older beats newer.
    private static func isBetterOriginal(_ a: URL, _ b: URL) -> Bool {
        let ca = looksLikeCopy(a), cb = looksLikeCopy(b)
        if ca != cb { return !ca }
        let da = Screenshots.creationDate(of: a), db = Screenshots.creationDate(of: b)
        if da != db { return da < db }
        return a.lastPathComponent.count < b.lastPathComponent.count
    }

    private static let copyPattern = try! NSRegularExpression(
        pattern: #"( \(\d+\)| copy( \d+)?| копия( \d+)?)$"#, options: [.caseInsensitive])

    static func looksLikeCopy(_ url: URL) -> Bool {
        let base = url.deletingPathExtension().lastPathComponent
        return copyPattern.firstMatch(in: base, range: NSRange(base.startIndex..., in: base)) != nil
    }

    /// Moves a file to the Trash (recoverable). The record's `to` is its place in the Trash, so Undo can put it back.
    static func trash(_ url: URL) throws -> RenameRecord {
        var resulting: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &resulting)
        return RenameRecord(from: url, to: (resulting as URL?) ?? url, date: Date())
    }
}
