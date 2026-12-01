// Renders the README demo GIF / vertical promo video frames.
// Builds a fake home folder (messy Desktop + Downloads), runs Broom's real tidy plan,
// duplicate scan and undo history on it, and draws Broom's real menu UI on top.
// Usage: see scripts/demo/make-demo.sh
import AppKit
import SwiftUI

let args = CommandLine.arguments
let mode = args.count > 1 ? args[1] : "panels"          // panels | gif | vertical
let outDir = URL(fileURLWithPath: args.count > 2 ? args[2] : "demo-out", isDirectory: true)
let ru = Category.russian
let W: CGFloat = 1280, H: CGFloat = 800
let fps = 30.0

// MARK: - Fake home

struct FakeFile { let name: String; let size: Int; let fill: UInt8 }

func makeFakeHome() -> URL {
    let home = outDir.appendingPathComponent("fake-home", isDirectory: true)
    try? FileManager.default.removeItem(at: home)
    let desk = home.appendingPathComponent("Desktop"), dl = home.appendingPathComponent("Downloads")
    try! FileManager.default.createDirectory(at: desk.appendingPathComponent("Projects"), withIntermediateDirectories: true)
    try! FileManager.default.createDirectory(at: dl, withIntermediateDirectories: true)
    try! Data("readme".utf8).write(to: desk.appendingPathComponent("Projects/README.md"))

    // Duplicates share size + fill byte; everything else gets a unique size.
    var n = 0
    func f(_ name: String, _ size: Int? = nil, _ fill: UInt8 = 7) -> FakeFile {
        n += 1
        return FakeFile(name: name, size: size ?? (40_000 + n * 7_919), fill: size == nil ? UInt8(n) : fill)
    }
    let desktopFiles: [FakeFile] = [
        f("Screenshot 2026-11-28 at 09.14.02.png", 1_210_000, 11),
        f("IMG_4821.HEIC"), f("Invoice_November.pdf", 240_000, 1), f("budget-2026.xlsx"),
        f("Screenshot 2026-11-29 at 18.40.11.png", 1_330_000, 12), f("vacation.mov", 62_000_000, 3),
        f("notes.md"), f("Telegram.dmg"), f("Lecture 7 slides.pptx", 4_200_000, 2),
        f("photos.zip", 18_500_000, 4), f("Contract_final.docx"), f("main.py"),
        f("Screenshot 2026-12-01 at 11.02.57.png", 1_090_000, 13), f("IMG_4822.HEIC"),
        f("Invoice_November (1).pdf", 240_000, 1), f("podcast.mp3"), f("Q4 report.numbers"),
        f("vacation (1).mov", 62_000_000, 3), f("todo.txt"), f("Contract_final_v2.docx"),
        f("Zoom.pkg"), f("photo_2026-11-30.jpg"), f("Lecture 7 slides (1).pptx", 4_200_000, 2),
        f("index.html"), f("Screenshot 2026-12-02 at 08.15.30.png", 1_420_000, 14),
        f("photos (1).zip", 18_500_000, 4), f("resume.pdf"),
        f("Screenshot 2026-12-02 at 09.47.03.png", 980_000, 15),
    ]
    let downloadFiles: [FakeFile] = [
        f("invoice-october.pdf"), f("lecture-notes.pdf"), f("song.mp3"), f("archive.zip"),
        f("design.fig"), f("data.csv"), f("IMG_5001.JPG"), f("report.docx"), f("app-installer.dmg"),
    ]
    var date = Date(timeIntervalSinceNow: -40 * 86_400)
    for (folder, files) in [(desk, desktopFiles), (dl, downloadFiles)] {
        for file in files {
            let url = folder.appendingPathComponent(file.name)
            try! Data(repeating: file.fill, count: file.size).write(to: url)
            date = date.addingTimeInterval(3_600)
            try! FileManager.default.setAttributes([.creationDate: date, .modificationDate: date], ofItemAtPath: url.path)
        }
    }
    let old = Date(timeIntervalSinceNow: -50 * 86_400)
    try! FileManager.default.setAttributes([.modificationDate: old], ofItemAtPath: desk.appendingPathComponent("Projects").path)
    return home
}

// MARK: - Rendering helpers

/// Borderless windows can't become key by default; the menu only looks "active" in a key window.
final class KeyWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

@MainActor
func snapshot<V: View>(_ view: V) -> NSImage {
    let host = NSHostingView(rootView: view)
    host.frame = CGRect(origin: .zero, size: host.fittingSize)
    let window = KeyWindow(contentRect: host.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.isOpaque = false
    window.backgroundColor = .clear
    window.appearance = NSAppearance(named: .darkAqua)
    window.contentView = host
    // Park it far off-screen, but make it the key window of an active app.
    window.setFrameOrigin(NSPoint(x: -20_000, y: -20_000))
    window.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.3))
    host.layoutSubtreeIfNeeded()
    let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
    host.cacheDisplay(in: host.bounds, to: rep)
    window.orderOut(nil)
    let image = NSImage(size: host.bounds.size)
    image.addRepresentation(rep)
    return image
}

struct PanelChrome: View {
    @ObservedObject var state: AppState
    var body: some View {
        MenuView()
            .environmentObject(state)
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.14)))
            // Draw controls as they look in the open (key) menu window.
            .environment(\.controlActiveState, .key)
    }
}

func savePNG(_ rep: NSBitmapImageRep, _ url: URL) {
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
}

func savePNG(_ image: NSImage, _ url: URL) {
    let rep = NSBitmapImageRep(data: image.tiffRepresentation!)!
    savePNG(rep, url)
}

// MARK: - Build all UI states with Broom's real logic

enum PanelKind: Int { case main1, preview, main2, dupes, main3 }

struct Built {
    var panels: [PanelKind: NSImage]
    var tidyCount: Int
    /// Desktop items before cleanup, in the order Finder would lay them out.
    var before: [(name: String, icon: NSImage, isFolder: Bool)]
    var tidiedIcon: NSImage
    var freed: String
    /// Real tidy result per category (folder name, file count), biggest first.
    var categories: [(name: String, count: Int)] = []
    /// Copies the duplicate finder sends to the Trash.
    var duplicateNames: [String] = []
}

@MainActor
func buildPanels(home: URL) -> Built {
    let state = AppState(home: home, screenshotFolder: home.appendingPathComponent("Desktop"), watch: false, persistsHistory: false)
    state.history = []
    var panels: [PanelKind: NSImage] = [:]
    let desk = state.desktop
    let urls = try! FileManager.default.contentsOfDirectory(at: desk, includingPropertiesForKeys: [.creationDateKey, .isDirectoryKey], options: [.skipsHiddenFiles])
    let before = urls
        .sorted { (try! $0.resourceValues(forKeys: [.creationDateKey]).creationDate!) < (try! $1.resourceValues(forKeys: [.creationDateKey]).creationDate!) }
        .map { url in
            (name: url.lastPathComponent,
             icon: NSWorkspace.shared.icon(forFile: url.path),
             isFolder: (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true)
        }

    panels[.main1] = snapshot(PanelChrome(state: state))

    state.planTidy(desk)
    let tidyCount = state.tidySelectedCount
    let categories = state.tidyGroups
        .map { (name: $0.category.folderName, count: $0.moves.count) }
        .sorted { $0.count > $1.count }
    panels[.preview] = snapshot(PanelChrome(state: state))

    // Do the real move (on the fake Desktop), but keep the user's real history file untouched.
    let moves = state.tidyPlan
    let (records, _) = Organizer.apply(moves, in: desk)
    let batch = UUID()
    state.cancelTidy()
    state.history = records.map { var r = $0; r.batch = batch; return r }.reversed()
    let tidiedIcon = NSWorkspace.shared.icon(forFile: desk.appendingPathComponent(Organizer.tidyFolderName).path)
    panels[.main2] = snapshot(PanelChrome(state: state))

    state.duplicateGroups = Duplicates.scan(folders: [state.desktop, state.downloads])
    let freed = ByteCountFormatter.string(fromByteCount: state.duplicateBytes, countStyle: .file)
    let duplicateNames = state.duplicateGroups.flatMap(\.extras).map(\.lastPathComponent)
    panels[.dupes] = snapshot(PanelChrome(state: state))

    state.duplicateGroups = []
    state.duplicatesMessage = String(localized: "Freed \(freed) 🎉")
    panels[.main3] = snapshot(PanelChrome(state: state))
    return Built(panels: panels, tidyCount: tidyCount, before: before, tidiedIcon: tidiedIcon, freed: freed,
                 categories: categories, duplicateNames: duplicateNames)
}

// MARK: - Main

MainActor.assumeIsolated {
    _ = NSApplication.shared
    NSApp.setActivationPolicy(.accessory)
    NSApp.appearance = NSAppearance(named: .darkAqua)
    try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

    let home = makeFakeHome()
    let built = buildPanels(home: home)
    if mode == "panels" {
        for (kind, image) in built.panels {
            savePNG(image, outDir.appendingPathComponent("panel-\(kind.rawValue).png"))
            print("panel-\(kind.rawValue): \(image.size)")
        }
        print("tidy \(built.tidyCount), freed \(built.freed), before \(built.before.count)")
        exit(0)
    }
    renderVideo(built: built, home: home)
}
