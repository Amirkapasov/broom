import Foundation
import Testing
@testable import Broom

/// A throwaway folder with files whose dates are old enough for Broom to touch them.
final class Sandbox {
    let root: URL
    private let fm = FileManager.default

    init() throws {
        root = fm.temporaryDirectory.appendingPathComponent("broom-tests-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: root) }

    @discardableResult
    func file(_ path: String, _ contents: String = UUID().uuidString, old: Bool = true) throws -> URL {
        let url = root.appendingPathComponent(path)
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(contents.utf8).write(to: url)
        if old { try age(url) }
        return url
    }

    @discardableResult
    func folder(_ path: String, old: Bool = true) throws -> URL {
        let url = root.appendingPathComponent(path, isDirectory: true)
        try fm.createDirectory(at: url, withIntermediateDirectories: true)
        if old { try age(url) }
        return url
    }

    func age(_ url: URL) throws {
        let date = Date(timeIntervalSinceNow: -3 * 86_400)
        try fm.setAttributes([.modificationDate: date, .creationDate: date], ofItemAtPath: url.path)
    }

    func exists(_ path: String) -> Bool { fm.fileExists(atPath: root.appendingPathComponent(path).path) }
}

@Suite("Tidy plan")
struct TidyPlanTests {
    @Test func sortsFilesByType() throws {
        let box = try Sandbox()
        try box.file("report.pdf")
        try box.file("budget.xlsx")
        try box.file("photo.jpg")
        try box.file("Screenshot 2026-12-01 at 10.00.00.png")
        try box.file("setup.dmg")
        try box.file("weird.xyz")

        let plan = Organizer.plan(folder: box.root, includeFolders: false)
        let byName = Dictionary(uniqueKeysWithValues: plan.map { ($0.url.lastPathComponent, $0.category) })
        #expect(byName["report.pdf"] == .documents)
        #expect(byName["budget.xlsx"] == .spreadsheets)
        #expect(byName["photo.jpg"] == .images)
        #expect(byName["Screenshot 2026-12-01 at 10.00.00.png"] == .screenshots)
        #expect(byName["setup.dmg"] == .installers)
        #expect(byName["weird.xyz"] == .other)
    }

    @Test func leavesUnsafeItemsAlone() throws {
        let box = try Sandbox()
        try box.file("half.crdownload")                  // still downloading
        try box.file("just-saved.pdf", old: false)       // saved seconds ago
        try box.file(".hidden")
        let target = try box.file("real.pdf")
        try FileManager.default.createSymbolicLink(at: box.root.appendingPathComponent("link.pdf"), withDestinationURL: target)

        let names = Organizer.plan(folder: box.root, includeFolders: false).map(\.url.lastPathComponent)
        #expect(names == ["real.pdf"])
    }

    @Test func foldersOnlyMoveWhenAsked() throws {
        let box = try Sandbox()
        try box.folder("Holiday photos")
        #expect(Organizer.plan(folder: box.root, includeFolders: false).isEmpty)
        #expect(Organizer.plan(folder: box.root, includeFolders: true).map(\.category) == [.folders])
    }

    @Test func keepsCodeProjectsAndBroomFolders() throws {
        let box = try Sandbox()
        try box.file("my-app/.git/HEAD")
        try box.age(box.folder("my-app"))
        try box.file("site/package.json")
        try box.age(box.folder("site"))
        try box.folder("Game.xcodeproj-holder/Game.xcodeproj")
        try box.age(box.folder("Game.xcodeproj-holder"))
        try box.folder("Документы")          // Broom's own category folder (Russian)
        try box.folder("Screenshots")         // …and English
        try box.folder("Tidied")              // the tidy folder itself
        try box.folder("Old stuff")           // an ordinary folder: this one may move

        let survey = Organizer.survey(folder: box.root, includeFolders: true)
        #expect(survey.moves.map(\.url.lastPathComponent) == ["Old stuff"])
        let kept = Dictionary(uniqueKeysWithValues: survey.kept.map { ($0.url.lastPathComponent, $0.reason) })
        #expect(kept["my-app"] == .codeProject)
        #expect(kept["site"] == .codeProject)
        #expect(kept["Game.xcodeproj-holder"] == .codeProject)
        #expect(kept["Документы"] == .broomFolder)
        #expect(kept["Screenshots"] == .broomFolder)
        #expect(kept["Tidied"] == nil)        // never listed, never moved
    }
}

@Suite("Moving and undo")
struct MoveUndoTests {
    @Test func tidyThenUndoRestoresEverything() throws {
        let box = try Sandbox()
        try box.file("a.pdf")
        try box.file("b.png")
        try box.file("c.zip")

        let plan = Organizer.plan(folder: box.root, includeFolders: false)
        let (records, errors) = Organizer.apply(plan, in: box.root)
        #expect(errors.isEmpty)
        #expect(records.count == 3)
        let tidy = Organizer.tidyFolderName
        #expect(box.exists("\(tidy)/\(Category.documents.folderName)/a.pdf"))
        #expect(!box.exists("a.pdf"))

        for record in records.reversed() { try Renamer.undo(record) }
        Organizer.removeEmptyFolders(around: records)
        #expect(box.exists("a.pdf") && box.exists("b.png") && box.exists("c.zip"))
        #expect(!box.exists(tidy))            // empty folders Broom made are gone
    }

    @Test func neverOverwritesAFile() throws {
        let box = try Sandbox()
        try box.file("\(Organizer.tidyFolderName)/\(Category.documents.folderName)/a.pdf", "already there")
        try box.file("a.pdf", "new one")

        let (records, _) = Organizer.apply(Organizer.plan(folder: box.root, includeFolders: false), in: box.root)
        #expect(records.first?.to.lastPathComponent == "a-2.pdf")
        let original = box.root.appendingPathComponent("\(Organizer.tidyFolderName)/\(Category.documents.folderName)/a.pdf")
        #expect(try String(contentsOf: original, encoding: .utf8) == "already there")
    }

    @Test func undoRefusesToClobberANewFile() throws {
        let box = try Sandbox()
        let url = try box.file("a.pdf")
        let record = try Renamer.rename(url, to: "renamed.pdf")
        try box.file("a.pdf", "someone made a new a.pdf")
        #expect(throws: (any Error).self) { try Renamer.undo(record) }
        #expect(box.exists("renamed.pdf"))
    }

    @Test func emptyFolderCleanupOnlyTouchesBroomFolders() throws {
        let box = try Sandbox()
        let mine = try box.folder("My empty folder")
        let record = RenameRecord(from: box.root.appendingPathComponent("x"), to: mine.appendingPathComponent("x"), date: Date())
        Organizer.removeEmptyFolders(around: [record])
        #expect(box.exists("My empty folder"))
    }
}

@Suite("Duplicates")
struct DuplicateTests {
    @Test func findsExactCopiesAndKeepsTheOriginal() throws {
        let box = try Sandbox()
        try box.file("report.pdf", "same bytes")
        try box.file("report (1).pdf", "same bytes")
        try box.file("other.pdf", "different!")      // same size, different content
        try box.file("notes.txt", "unique")

        let groups = Duplicates.scan(folders: [box.root])
        #expect(groups.count == 1)
        #expect(groups.first?.keep.lastPathComponent == "report.pdf")
        #expect(groups.first?.extras.map(\.lastPathComponent) == ["report (1).pdf"])
    }

    @Test func ignoresProjectFoldersButChecksBroomCategories() throws {
        let box = try Sandbox()
        let tidy = Organizer.tidyFolderName
        try box.file("a.zip", "zip bytes")
        try box.file("\(tidy)/\(Category.archives.folderName)/a (1).zip", "zip bytes")      // counts
        try box.file("\(tidy)/\(Category.folders.folderName)/app/build/x.bin", "bin")      // ignored
        try box.file("\(tidy)/\(Category.folders.folderName)/app/build/y.bin", "bin")      // ignored
        try box.file("project/a.zip", "zip bytes")                                          // ignored

        let groups = Duplicates.scan(folders: [box.root])
        #expect(groups.count == 1)
        #expect(groups.first?.extras.map(\.lastPathComponent) == ["a (1).zip"])
    }

    @Test func copyNamesAreRecognised() {
        #expect(Duplicates.looksLikeCopy(URL(fileURLWithPath: "/x/report (2).pdf")))
        #expect(Duplicates.looksLikeCopy(URL(fileURLWithPath: "/x/report copy.pdf")))
        #expect(Duplicates.looksLikeCopy(URL(fileURLWithPath: "/x/отчёт копия.pdf")))
        #expect(!Duplicates.looksLikeCopy(URL(fileURLWithPath: "/x/apple-invoice-2026-12-02.png")))
    }
}

@Suite("Screenshot names")
struct NamingTests {
    @Test func recognisesScreenshotsInAnyLanguageAndSpacing() {
        #expect(Screenshots.needsName(URL(fileURLWithPath: "/d/Screenshot 2026-12-02 at 10.01.11.png")))
        // Russian macOS uses a non-breaking space before the dash.
        #expect(Screenshots.needsName(URL(fileURLWithPath: "/d/Снимок экрана\u{00A0}— 2026-12-02 в 01.47.11.png")))
        #expect(!Screenshots.needsName(URL(fileURLWithPath: "/d/apple-invoice-2026-12-02.png")))
        #expect(!Screenshots.needsName(URL(fileURLWithPath: "/d/Screenshot 2026-12-02.pdf")))
    }

    @Test func slugsAreShortAndClean() {
        #expect(Slug.make("Invoice #42 — Apple!") == "invoice-42-apple")
        #expect(Slug.make("Рейс Алматы — Стамбул") == "рейс-алматы-стамбул")
        #expect(Slug.make("one two three four five six seven").split(separator: "-").count == 6)
    }

    @Test func headlineBeatsMenuBar() {
        let content = ImageContent(lines: [
            TextLine(text: "Finder File Edit", top: 0.005, left: 0.01, width: 0.2, height: 0.015),
            TextLine(text: "How to Train Your", top: 0.21, left: 0.12, width: 0.3, height: 0.067),
            TextLine(text: "Neural Network", top: 0.29, left: 0.12, width: 0.27, height: 0.067),
            TextLine(text: "A beginner friendly guide", top: 0.43, left: 0.12, width: 0.4, height: 0.026),
            TextLine(text: "Posted by Anna", top: 0.47, left: 0.12, width: 0.2, height: 0.021),
        ], labels: [])
        #expect(Namer.heuristicSlug(for: content) == "how-to-train-your-neural-network")
    }
}

@Suite("Auto-tidy")
@MainActor
struct AutoTidyTests {
    let week: TimeInterval = 7 * 86_400

    @Test func ageFilterUsesTheLatestTouch() throws {
        let box = try Sandbox()
        try box.file("old.pdf")   // edited days ago, but added to this folder just now
        let inEightDays = Date(timeIntervalSinceNow: 8 * 86_400)
        #expect(Organizer.survey(folder: box.root, includeFolders: false, olderThan: week).moves.isEmpty)
        #expect(Organizer.survey(folder: box.root, includeFolders: false, olderThan: week, now: inEightDays).moves.count == 1)
        #expect(Organizer.survey(folder: box.root, includeFolders: false, olderThan: 30 * 86_400, now: inEightDays).moves.isEmpty)
    }

    @Test func movesOldFilesNeverFoldersAndUndoesAsOneBatch() throws {
        let box = try Sandbox()
        try box.file("Desktop/old-report.pdf")
        try box.file("Desktop/old-photo.jpg")
        try box.file("Downloads/old-setup.dmg")
        try box.folder("Desktop/Projects")
        let state = AppState(home: box.root, screenshotFolder: box.root.appendingPathComponent("Desktop"),
                             watch: false, persistsHistory: false)
        defer { state.autoTidy = false }
        state.autoTidyDays = 7
        state.autoTidy = true                          // runs once right away: nothing is a week old yet
        #expect(box.exists("Desktop/old-report.pdf"))

        let moved = state.runAutoTidy(now: Date(timeIntervalSinceNow: 8 * 86_400))
        #expect(moved == 3)
        #expect(box.exists("Desktop/Projects"))
        #expect(!box.exists("Desktop/old-report.pdf"))
        #expect(state.lastBatchSize == 3)

        state.undoLastBatch()
        #expect(box.exists("Desktop/old-report.pdf") && box.exists("Desktop/old-photo.jpg") && box.exists("Downloads/old-setup.dmg"))
    }

    @Test func doesNothingWhenOff() throws {
        let box = try Sandbox()
        try box.file("Desktop/old.pdf")
        let state = AppState(home: box.root, screenshotFolder: box.root.appendingPathComponent("Desktop"),
                             watch: false, persistsHistory: false)
        state.autoTidy = false
        #expect(state.runAutoTidy(now: Date(timeIntervalSinceNow: 90 * 86_400)) == 0)
        #expect(box.exists("Desktop/old.pdf"))
    }

    @Test func refusesSystemAndHomeFolders() throws {
        let box = try Sandbox()
        let state = AppState(home: box.root, screenshotFolder: box.root, watch: false, persistsHistory: false)
        let home = FileManager.default.homeDirectoryForCurrentUser
        for path in ["/", "/System", "/System/Library", "/Applications", "/Users", home.path, home.path + "/Library/Caches"] {
            #expect(state.isProtected(URL(fileURLWithPath: path)), "\(path) should be protected")
        }
        for path in [home.path + "/Documents", home.path + "/Desktop", "/Volumes/USB"] {
            #expect(!state.isProtected(URL(fileURLWithPath: path)), "\(path) should be allowed")
        }
    }
}

@Suite("Languages")
struct LanguageTests {
    @Test func followsTheLanguageMacOSActuallyShows() {
        // Kazakh first, Russian second: macOS shows Russian, so Broom does too.
        #expect(Language.pick(from: ["kk-KZ", "ru-KZ"]) == "ru")
        #expect(Language.pick(from: ["de-DE", "en-US"]) == "de")
        #expect(Language.pick(from: ["pt-BR"]) == "pt-BR")
        #expect(Language.pick(from: ["zh-Hans-CN"]) == "zh-Hans")
        #expect(Language.pick(from: ["fi-FI"]) == "en")          // not translated yet → English
    }

    @Test func everyLanguageNamesEveryFolder() {
        for language in Language.supported {
            #expect(!Category.tidyFolderName(in: language).isEmpty)
            let names = Category.allCases.map { $0.folderName(in: language) }
            #expect(Set(names).count == names.count, "\(language) has two categories with the same folder name")
        }
    }

    @Test func recognisesItsFoldersInAnyLanguage() {
        for name in ["Разобрано", "Tidied", "Aufgeräumt", "整理済み", "Документы", "Bildschirmfotos", "截屏"] {
            #expect(Organizer.ownFolderNames.contains(name), "\(name)")
        }
        #expect(!Organizer.ownFolderNames.contains("Holiday photos"))
    }
}
