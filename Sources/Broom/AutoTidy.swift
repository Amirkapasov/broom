import AppKit
import UserNotifications

// MARK: - Auto-tidy

extension AppState {
    static let autoTidyChoices: [(days: Int, label: String)] = [
        (1, String(localized: "1 day")), (7, String(localized: "1 week")), (30, String(localized: "1 month")),
    ]

    func startAutoTidyTimer() {
        autoTidyTimer?.invalidate()
        // Check every hour; the first check comes shortly after launch.
        autoTidyTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.runAutoTidy() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) { [weak self] in self?.runAutoTidy() }
    }

    /// Moves files untouched for `autoTidyDays` out of Desktop and Downloads into their tidy folders.
    /// Never moves folders, and everything it does can be undone as one batch.
    @discardableResult
    func runAutoTidy(now: Date = Date()) -> Int {
        guard autoTidy, tidyPlan.isEmpty else { return 0 }   // don't pull files out from under an open preview
        let batch = UUID()
        var moved: [RenameRecord] = []
        for source in [desktop, downloads] {
            let moves = Organizer.survey(folder: source, includeFolders: false,
                                         olderThan: TimeInterval(autoTidyDays) * 86_400, now: now).moves
            guard !moves.isEmpty else { continue }
            let (records, _) = Organizer.apply(moves, in: source)
            moved += records.map { var r = $0; r.batch = batch; return r }
        }
        guard !moved.isEmpty else { return 0 }
        history.insert(contentsOf: moved.reversed(), at: 0)
        saveHistory()
        suggestions.removeAll { s in moved.contains { $0.from == s.url } }

        let time = now.formatted(date: .omitted, time: .shortened)
        lastAutoTidy = String(localized: "Last auto-tidy: \(moved.count) files, \(time)")
        let age = Self.autoTidyChoices.first { $0.days == autoTidyDays }?.label ?? String(autoTidyDays)
        Notifier.post(title: String(localized: "Broom tidied \(moved.count) files"),
                      body: String(localized: "Untouched for \(age), now in \(Organizer.tidyFolderName). Open Broom to undo."))
        return moved.count
    }
}

// MARK: - Any folder

extension AppState {
    /// Folders that must never be tidied: tidying the top level of these could move system or app data.
    func isProtected(_ url: URL) -> Bool {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().path
        let home = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.resolvingSymlinksInPath().path
        let exact: Set<String> = ["/", "/Users", "/Applications", "/System", "/Library", "/private", "/Volumes",
                                  "/usr", "/bin", "/sbin", "/opt", "/etc", "/var", home]
        if exact.contains(path) { return true }
        let insideProtected = ["/System/", "/Library/", "/usr/", "/bin/", "/sbin/", "/private/", "/Applications/",
                               home + "/Library/"]
        return insideProtected.contains { path.hasPrefix($0) } || path == home + "/Library"
    }

    func chooseFolderToClean() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = String(localized: "Clean Up")
        panel.message = String(localized: "Pick a folder. Broom shows what it would move before anything happens.")
        let handle: (NSApplication.ModalResponse) -> Void = { [weak self] response in
            guard response == .OK, let url = panel.url else { return }
            self?.cleanUp(url)
        }
        // Attach to the open menu window when possible, so the menu stays put and shows the preview.
        if let window = NSApp.keyWindow {
            panel.beginSheetModal(for: window, completionHandler: handle)
        } else {
            NSApp.activate(ignoringOtherApps: true)
            handle(panel.runModal())
        }
    }

    func cleanUp(_ url: URL) {
        guard !isProtected(url) else {
            lastError = String(localized: "Broom won't tidy \(url.path): it's a system or home folder.")
            return
        }
        if url.standardizedFileURL != desktop.standardizedFileURL, url.standardizedFileURL != downloads.standardizedFileURL {
            customFolders.removeAll { $0.standardizedFileURL == url.standardizedFileURL }
            customFolders.insert(url, at: 0)
            if customFolders.count > 3 { customFolders.removeLast(customFolders.count - 3) }
        }
        planTidy(url)
    }

    func forget(_ url: URL) {
        customFolders.removeAll { $0 == url }
    }
}

// MARK: - Notifications

enum Notifier {
    /// UserNotifications only works inside an .app bundle; `swift run` and the tests skip it.
    private static var available: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    static func requestPermission() {
        guard available else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func post(title: String, body: String) {
        guard available else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }
}
