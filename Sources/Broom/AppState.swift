import Foundation
import SwiftUI
import ServiceManagement

struct Suggestion: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    var proposedName: String = ""
    var engine: Namer.Engine?
    var isAnalyzing = true
}

@MainActor
final class AppState: ObservableObject {
    @Published var suggestions: [Suggestion] = []
    @Published var history: [RenameRecord] = []
    /// False for tests and the demo renderer, so they never touch the user's real undo history.
    let persistsHistory: Bool
    @Published var lastError: String?
    @Published var autoRename = UserDefaults.standard.bool(forKey: "autoRename") {
        didSet { UserDefaults.standard.set(autoRename, forKey: "autoRename") }
    }

    // Tidy: what one click would move, before the user confirms.
    @Published var tidyPlan: [PlannedMove] = []
    @Published var tidySource: URL?
    /// Folders that stay put during this tidy (code projects, Broom's own folders).
    @Published var tidyKept: [KeptFolder] = []
    @Published var excludedCategories: Set<Category> = []
    @Published var includeFolders = UserDefaults.standard.bool(forKey: "includeFolders") {
        didSet { UserDefaults.standard.set(includeFolders, forKey: "includeFolders") }
    }

    let desktop: URL
    let downloads: URL

    // Auto-tidy: every hour, move files untouched for `autoTidyDays` out of Desktop and Downloads.
    @Published var autoTidy = UserDefaults.standard.bool(forKey: "autoTidy") {
        didSet {
            UserDefaults.standard.set(autoTidy, forKey: "autoTidy")
            if autoTidy { Notifier.requestPermission(); runAutoTidy() }
        }
    }
    @Published var autoTidyDays = UserDefaults.standard.object(forKey: "autoTidyDays") as? Int ?? 7 {
        didSet { UserDefaults.standard.set(autoTidyDays, forKey: "autoTidyDays") }
    }
    /// e.g. "Last auto-tidy: 12 files, 10:41"
    @Published var lastAutoTidy: String?
    var autoTidyTimer: Timer?

    /// Extra folders the user picked to clean up, shown as their own buttons (most recent first).
    @Published var customFolders: [URL] = (UserDefaults.standard.stringArray(forKey: "customFolders") ?? [])
        .map { URL(fileURLWithPath: $0, isDirectory: true) }
        .filter { FileManager.default.fileExists(atPath: $0.path) } {
        didSet { UserDefaults.standard.set(customFolders.map(\.path), forKey: "customFolders") }
    }

    let folder: URL
    let aiStatus = Namer.aiStatus

    private var watcher: FolderWatcher?
    /// Files that already existed or were already handled — never proposed twice automatically.
    private var known: Set<URL> = []

    var pendingCount: Int { suggestions.filter { !$0.isAnalyzing }.count }

    /// `home` and `screenshotFolder` can point elsewhere (used to render the demo on a fake Desktop).
    init(home: URL = FileManager.default.homeDirectoryForCurrentUser,
         screenshotFolder: URL = Screenshots.folder,
         watch: Bool = true,
         persistsHistory: Bool = true) {
        self.persistsHistory = persistsHistory
        history = persistsHistory ? HistoryStore.load() : []
        desktop = home.appendingPathComponent("Desktop", isDirectory: true)
        downloads = home.appendingPathComponent("Downloads", isDirectory: true)
        folder = screenshotFolder
        known = Set(Screenshots.list(in: folder))
        if watch {
            watcher = FolderWatcher(folder: folder) { [weak self] in
                Task { @MainActor in self?.checkForNewScreenshots() }
            }
            startAutoTidyTimer()
        }
    }

    /// Count of old screenshots with default names still sitting in the folder.
    var backlogCount: Int {
        Screenshots.list(in: folder).filter { url in !suggestions.contains { $0.url == url } }.count
    }

    // MARK: - Finding screenshots

    private func checkForNewScreenshots() {
        let fresh = Screenshots.list(in: folder).filter { !known.contains($0) }
        guard !fresh.isEmpty else { return }
        fresh.forEach { known.insert($0) }
        propose(fresh, autoApply: autoRename)
    }

    /// "Clean up" button: propose names for every old screenshot in the folder.
    func scanBacklog() {
        let queued = Set(suggestions.map(\.url))
        let all = Screenshots.list(in: folder).filter { !queued.contains($0) }
        all.forEach { known.insert($0) }
        propose(all, autoApply: false)
    }

    private func propose(_ urls: [URL], autoApply: Bool) {
        for url in urls {
            let suggestion = Suggestion(url: url)
            suggestions.append(suggestion)
            Task { await analyze(suggestion.id, url: url, autoApply: autoApply) }
        }
    }

    private func analyze(_ id: UUID, url: URL, autoApply: Bool) async {
        let content = await Task.detached(priority: .userInitiated) {
            (try? ImageAnalyzer.analyze(url)) ?? .empty
        }.value
        let (slug, engine) = await Namer.slug(for: content)

        guard let index = suggestions.firstIndex(where: { $0.id == id }) else { return }
        suggestions[index].proposedName = Renamer.fileName(slug: slug, for: url)
        suggestions[index].engine = engine
        suggestions[index].isAnalyzing = false

        if autoApply { accept(suggestions[index]) }
    }

    // MARK: - Actions

    func accept(_ suggestion: Suggestion) {
        guard !suggestion.isAnalyzing else { return }
        do {
            var record = try Renamer.rename(suggestion.url, to: suggestion.proposedName)
            record.batch = currentRenameBatch
            history.insert(record, at: 0)
            saveHistory()
            known.insert(record.to)
            suggestions.removeAll { $0.id == suggestion.id }
        } catch {
            lastError = String(localized: "Couldn't rename \(suggestion.url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    private var currentRenameBatch = UUID()

    func acceptAll() {
        currentRenameBatch = UUID()
        suggestions.filter { !$0.isAnalyzing }.forEach(accept)
        currentRenameBatch = UUID()
    }

    func skip(_ suggestion: Suggestion) {
        suggestions.removeAll { $0.id == suggestion.id }
    }

    func updateName(_ suggestion: Suggestion, to name: String) {
        guard let index = suggestions.firstIndex(where: { $0.id == suggestion.id }) else { return }
        suggestions[index].proposedName = name
    }

    func undo(_ record: RenameRecord) {
        undo([record])
    }

    private func undo(_ records: [RenameRecord]) {
        var failed: [String] = []
        for record in records {
            do {
                try Renamer.undo(record)
                known.insert(record.from)
                history.removeAll { $0.id == record.id }
            } catch {
                failed.append(record.to.lastPathComponent)
            }
        }
        saveHistory()
        Organizer.removeEmptyFolders(around: records)
        if !failed.isEmpty {
            let names = failed.prefix(3).joined(separator: ", ") + (failed.count > 3 ? "…" : "")
            lastError = String(localized: "Couldn't put back: \(names)")
        }
    }

    /// Undo the whole last click: a tidy-up or a "Rename all".
    func undoLastBatch() {
        guard let latest = history.first else { return }
        let batch: [RenameRecord]
        if let id = latest.batch {
            batch = history.filter { $0.batch == id }
        } else {
            batch = history.filter { latest.date.timeIntervalSince($0.date) < 60 }
        }
        undo(batch)
    }

    var lastBatchSize: Int {
        guard let id = history.first?.batch else { return history.isEmpty ? 0 : 1 }
        return history.filter { $0.batch == id }.count
    }

    func saveHistory() {
        if persistsHistory { HistoryStore.save(history) }
    }

    // MARK: - Open at login

    /// Mirrors the system's login item setting (the user can also change it in System Settings → General → Login Items).
    @Published var opensAtLogin = SMAppService.mainApp.status == .enabled

    func setOpensAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            lastError = String(localized: "Couldn't change Open at login: \(error.localizedDescription)")
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }

    // MARK: - Duplicates

    @Published var duplicateGroups: [DuplicateGroup] = []
    @Published var isScanningDuplicates = false
    /// Shown after a scan finds nothing, so the button doesn't look broken.
    @Published var duplicatesMessage: String?

    var duplicateCount: Int { duplicateGroups.reduce(0) { $0 + $1.extras.count } }
    var duplicateBytes: Int64 { duplicateGroups.reduce(0) { $0 + $1.wasted } }

    func findDuplicates() {
        isScanningDuplicates = true
        duplicatesMessage = nil
        let folders = [desktop, downloads] + customFolders
        Task {
            let groups = await Task.detached(priority: .userInitiated) { Duplicates.scan(folders: folders) }.value
            duplicateGroups = groups
            isScanningDuplicates = false
            if groups.isEmpty { duplicatesMessage = String(localized: "No duplicates found ✨") }
        }
    }

    func cancelDuplicates() {
        duplicateGroups = []
    }

    /// Moves every extra copy to the Trash (recoverable, and undoable from Broom).
    func trashDuplicates() {
        let batch = UUID()
        var failed: [String] = []
        for url in duplicateGroups.flatMap(\.extras) {
            do {
                var record = try Duplicates.trash(url)
                record.batch = batch
                history.insert(record, at: 0)
            } catch {
                failed.append(url.lastPathComponent)
            }
        }
        saveHistory()
        let freed = ByteCountFormatter.string(fromByteCount: duplicateBytes, countStyle: .file)
        duplicatesMessage = failed.isEmpty ? String(localized: "Freed \(freed) 🎉") : String(localized: "Couldn't move to Trash: \(failed.count)")
        duplicateGroups = []
    }

    // MARK: - Tidy

    func messCount(in folder: URL) -> Int {
        Organizer.plan(folder: folder, includeFolders: includeFolders).count
    }

    func planTidy(_ folder: URL) {
        tidySource = folder
        excludedCategories = []
        let survey = Organizer.survey(folder: folder, includeFolders: includeFolders)
        tidyPlan = survey.moves
        tidyKept = survey.kept
    }

    func cancelTidy() {
        tidyPlan = []
        tidyKept = []
        tidySource = nil
    }

    /// Plan grouped by category, in a stable order.
    var tidyGroups: [(category: Category, moves: [PlannedMove])] {
        Category.allCases.compactMap { category in
            let moves = tidyPlan.filter { $0.category == category }
            return moves.isEmpty ? nil : (category, moves)
        }
    }

    var tidySelectedCount: Int {
        tidyPlan.filter { !excludedCategories.contains($0.category) }.count
    }

    func toggle(_ category: Category) {
        if excludedCategories.contains(category) { excludedCategories.remove(category) }
        else { excludedCategories.insert(category) }
    }

    func applyTidy() {
        guard let source = tidySource else { return }
        let moves = tidyPlan.filter { !excludedCategories.contains($0.category) }
        let batch = UUID()
        let (records, errors) = Organizer.apply(moves, in: source)
        let stamped = records.map { record -> RenameRecord in
            var r = record; r.batch = batch; return r
        }
        history.insert(contentsOf: stamped.reversed(), at: 0)
        saveHistory()
        // Files moved away are no longer "screenshots waiting for a name" here.
        suggestions.removeAll { s in moves.contains { $0.url == s.url } }
        if !errors.isEmpty {
            lastError = String(localized: "Not moved (\(errors.count)): \(errors.first ?? "")")
        }
        cancelTidy()
    }
}
