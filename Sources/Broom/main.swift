import Foundation
import SwiftUI

struct BroomApp: App {
    @StateObject private var state = AppState()

    var body: some Scene {
        MenuBarExtra {
            MenuView().environmentObject(state)
        } label: {
            Image(systemName: state.suggestions.isEmpty ? "sparkles" : "sparkles.rectangle.stack.fill")
        }
        .menuBarExtraStyle(.window)
    }
}

// CLI: `Broom --suggest <image>...` prints the name Broom would give, without renaming anything.
let args = CommandLine.arguments
// CLI: `Broom --list` shows which files in the screenshot folder Broom would pick up.
if args.count > 1, args[1] == "--list" {
    print("folder: \(Screenshots.folder.path)")
    Screenshots.list(in: Screenshots.folder).forEach { print("  \($0.lastPathComponent)") }
    exit(0)
}
// CLI: `Broom --plan <folder>` shows where each file would go. Moves nothing.
if args.count > 2, args[1] == "--plan" {
    let folder = URL(fileURLWithPath: (args[2] as NSString).expandingTildeInPath, isDirectory: true)
    let plan = Organizer.plan(folder: folder, includeFolders: args.contains("--folders"))
    print("\(folder.path)/\(Organizer.tidyFolderName)/  (\(plan.count) items)")
    for category in Category.allCases {
        let moves = plan.filter { $0.category == category }
        guard !moves.isEmpty else { continue }
        print("  \(category.folderName)/  ← \(moves.count)")
        moves.prefix(5).forEach { print("      \($0.url.lastPathComponent)") }
        if moves.count > 5 { print("      …") }
    }
    exit(0)
}
// CLI: `Broom --dupes` lists duplicates on Desktop and in Downloads. Deletes nothing.
if args.count > 1, args[1] == "--dupes" {
    let home = FileManager.default.homeDirectoryForCurrentUser
    let groups = Duplicates.scan(folders: [home.appendingPathComponent("Desktop"), home.appendingPathComponent("Downloads")])
    let total = groups.reduce(Int64(0)) { $0 + $1.wasted }
    print("\(groups.reduce(0) { $0 + $1.extras.count }) duplicates, \(ByteCountFormatter.string(fromByteCount: total, countStyle: .file)) to free")
    for g in groups {
        print("  keep  \(g.keep.path.replacingOccurrences(of: home.path, with: "~"))")
        g.extras.forEach { print("  trash \($0.path.replacingOccurrences(of: home.path, with: "~"))") }
    }
    exit(0)
}
if args.count > 2, args[1] == "--suggest" {
    print("engine: \(Namer.aiStatus)")
    for path in args.dropFirst(2) {
        let url = URL(fileURLWithPath: path)
        let content = (try? ImageAnalyzer.analyze(url)) ?? .empty
        let (slug, engine) = await Namer.slug(for: content)
        print("\(url.lastPathComponent)  →  \(Renamer.fileName(slug: slug, for: url))  [\(engine.rawValue)]")
    }
    exit(0)
}

BroomApp.main()
