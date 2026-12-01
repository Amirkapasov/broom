import SwiftUI
import AppKit

struct MenuView: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            Divider()

            if !state.tidyPlan.isEmpty {
                TidyPreview()
            } else if !state.duplicateGroups.isEmpty {
                DuplicatesPreview()
            } else {
                tidyButtons
                Divider()
                screenshotSection
            }

            if !state.history.isEmpty && state.tidyPlan.isEmpty && state.duplicateGroups.isEmpty {
                Divider()
                historySection
            }

            if let error = state.lastError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .onTapGesture { state.lastError = nil }
            }

            Divider()
            footer
        }
        .padding(14)
        .frame(width: 380)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(verbatim: "🧹 Broom").font(.headline)
            Spacer()
            Label(Namer.aiAvailable ? LocalizedStringKey("Apple Intelligence") : "OCR mode",
                  systemImage: Namer.aiAvailable ? "apple.intelligence" : "text.viewfinder")
                .font(.caption)
                .foregroundStyle(.secondary)
                .help(state.aiStatus)
        }
    }

    // MARK: Tidy

    private var tidyButtons: some View {
        VStack(spacing: 8) {
            TidyButton(title: "Clean up Desktop", symbol: "menubar.dock.rectangle", folder: state.desktop)
            TidyButton(title: "Clean up Downloads", symbol: "arrow.down.circle", folder: state.downloads)
            ForEach(state.customFolders, id: \.self) { url in
                TidyButton(title: "Clean up \(Language.displayName(of: url))", symbol: "folder", folder: url, compact: true)
                    .contextMenu {
                        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                        Button("Forget This Folder") { state.forget(url) }
                    }
            }
            Button {
                state.chooseFolderToClean()
            } label: {
                Label("Clean up another folder…", systemImage: "folder.badge.plus")
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.borderless)
            .font(.callout)
            .foregroundStyle(Color.accentColor)
            Button {
                state.findDuplicates()
            } label: {
                HStack {
                    Image(systemName: "doc.on.doc")
                    Text("Find duplicates")
                    Spacer()
                    if state.isScanningDuplicates {
                        ProgressView().controlSize(.small)
                    } else if let message = state.duplicatesMessage {
                        Text(message).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .disabled(state.isScanningDuplicates)
            Toggle("Also move folders", isOn: $state.includeFolders)
                .toggleStyle(.checkbox)
                .font(.caption)
                .frame(maxWidth: .infinity, alignment: .leading)
            autoTidyRow
        }
    }

    private var autoTidyRow: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Toggle("Auto-tidy files untouched for", isOn: $state.autoTidy)
                    .toggleStyle(.checkbox)
                Picker("", selection: $state.autoTidyDays) {
                    ForEach(AppState.autoTidyChoices, id: \.days) { Text($0.label).tag($0.days) }
                }
                .labelsHidden()
                .fixedSize()
                .controlSize(.small)
            }
            .font(.caption)
            Group {
                if let last = state.lastAutoTidy { Text(last) }
                else { Text("Desktop and Downloads, checked every hour. Folders are never moved.") }
            }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.leading, 20)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Screenshot names

    @ViewBuilder
    private var screenshotSection: some View {
        if state.suggestions.isEmpty {
            HStack {
                Text("Screenshot names").font(.subheadline.bold())
                Spacer()
                let backlog = state.backlogCount
                Button(backlog > 0 ? "Name \(backlog) screenshots" as LocalizedStringKey : "All named ✓") { state.scanBacklog() }
                    .disabled(backlog == 0)
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Suggested names").font(.subheadline.bold())
                    Spacer()
                    Button("Rename all \(state.pendingCount)") { state.acceptAll() }
                        .buttonStyle(.borderedProminent)
                        .disabled(state.pendingCount == 0)
                }
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(state.suggestions) { SuggestionRow(suggestion: $0) }
                    }
                }
                .frame(maxHeight: 260)
            }
        }
    }

    // MARK: History

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Recent").font(.subheadline.bold())
                Spacer()
                Button {
                    state.undoLastBatch()
                } label: {
                    Label("Undo last (\(state.lastBatchSize))", systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            ForEach(state.history.prefix(3)) { record in
                HStack {
                    Text(record.to.deletingLastPathComponent().lastPathComponent + "/" + record.to.lastPathComponent)
                        .font(.caption.monospaced())
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer()
                    Button("Undo") { state.undo(record) }
                        .buttonStyle(.borderless)
                        .font(.caption)
                }
            }
        }
    }

    private var footer: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Toggle("Auto-name new screenshots", isOn: $state.autoRename)
                Toggle("Open at login", isOn: Binding(get: { state.opensAtLogin }, set: { state.setOpensAtLogin($0) }))
            }
            .toggleStyle(.checkbox)
            .font(.caption)
            Spacer()
            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.borderless)
                .font(.caption)
        }
    }
}

struct TidyButton: View {
    @EnvironmentObject var state: AppState
    let title: LocalizedStringKey
    let symbol: String
    let folder: URL
    /// Smaller button for folders the user added.
    var compact = false

    var body: some View {
        let count = state.messCount(in: folder)
        Button {
            state.planTidy(folder)
        } label: {
            HStack {
                Image(systemName: symbol)
                Text(title)
                Spacer()
                Text(count == 0 ? "clean ✨" : "\(count) items" as LocalizedStringKey)
                    .foregroundStyle(count == 0 ? Color.secondary : Color.primary)
                    .monospacedDigit()
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(count == 0 ? .gray : .accentColor)
        .controlSize(compact ? .regular : .large)
        .disabled(count == 0)
    }
}

/// "Here's what will happen" — shown before anything moves.
struct TidyPreview: View {
    @EnvironmentObject var state: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                let source = state.tidySource.map(Language.displayName(of:)) ?? ""
                Text("Clean up \(source)").font(.subheadline.bold())
                Text("Everything goes into one folder: \(source)/\(Organizer.tidyFolderName)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ScrollView {
                VStack(spacing: 4) {
                    ForEach(state.tidyGroups, id: \.category) { group in
                        CategoryRow(category: group.category, moves: group.moves)
                    }
                }
            }
            .frame(maxHeight: 340)

            if !state.tidyKept.isEmpty {
                KeptFoldersNote(kept: state.tidyKept)
            }

            HStack {
                Button("Cancel") { state.cancelTidy() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button {
                    state.applyTidy()
                } label: {
                    Label("Tidy \(state.tidySelectedCount) items", systemImage: "sparkles")
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(state.tidySelectedCount == 0)
            }
            Text("You can undo this in one click.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

/// Which copies stay, which go to the Trash, and how much space that frees.
struct DuplicatesPreview: View {
    @EnvironmentObject var state: AppState

    private var freed: String { ByteCountFormatter.string(fromByteCount: state.duplicateBytes, countStyle: .file) }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(state.duplicateCount) duplicates · \(freed)").font(.subheadline.bold())
                Text("Same content, byte for byte. The original stays, copies go to the Trash.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(state.duplicateGroups) { group in
                        VStack(alignment: .leading, spacing: 2) {
                            Label(group.keep.lastPathComponent, systemImage: "checkmark.circle.fill")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.green)
                                .lineLimit(1).truncationMode(.middle)
                            ForEach(group.extras, id: \.self) { url in
                                Label(url.lastPathComponent, systemImage: "trash")
                                    .font(.caption)
                                    .strikethrough()
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1).truncationMode(.middle)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(6)
                        .background(RoundedRectangle(cornerRadius: 6).fill(.quaternary.opacity(0.5)))
                    }
                }
            }
            .frame(maxHeight: 340)
            HStack {
                Button("Cancel") { state.cancelDuplicates() }
                    .keyboardShortcut(.cancelAction)
                Spacer()
                Button {
                    state.trashDuplicates()
                } label: {
                    Label("Move \(state.duplicateCount) to Trash", systemImage: "trash")
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .keyboardShortcut(.defaultAction)
            }
            Text("Files go to the Trash, not deleted. You can undo in one click.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
    }
}

/// "Left in place: amir_cap (code project), …" — so nobody wonders where their project went.
struct KeptFoldersNote: View {
    let kept: [KeptFolder]

    var body: some View {
        let shown = kept.prefix(3).map { "\($0.url.lastPathComponent) (\($0.reason.label))" }.joined(separator: ", ")
        Label {
            if kept.count > 3 {
                Text("Left in place: \(shown) and \(kept.count - 3) more")
            } else {
                Text("Left in place: \(shown)")
            }
        } icon: {
            Image(systemName: "lock.shield")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .help(kept.map { "\($0.url.lastPathComponent) — \($0.reason.label)" }.joined(separator: "\n"))
    }
}

struct CategoryRow: View {
    @EnvironmentObject var state: AppState
    let category: Category
    let moves: [PlannedMove]

    private var included: Bool { !state.excludedCategories.contains(category) }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Toggle("", isOn: Binding(get: { included }, set: { _ in state.toggle(category) }))
                .toggleStyle(.checkbox)
                .labelsHidden()
            Image(systemName: category.symbol)
                .frame(width: 18)
                .foregroundStyle(included ? Color.accentColor : Color.secondary)
            VStack(alignment: .leading, spacing: 1) {
                HStack {
                    Text(category.folderName).font(.callout.weight(.medium))
                    Spacer()
                    Text("\(moves.count)").font(.callout).monospacedDigit().foregroundStyle(.secondary)
                }
                Text(moves.prefix(3).map(\.url.lastPathComponent).joined(separator: ", ") + (moves.count > 3 ? "…" : ""))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 6).fill(.quaternary.opacity(included ? 0.5 : 0.2)))
        .opacity(included ? 1 : 0.55)
    }
}

struct SuggestionRow: View {
    @EnvironmentObject var state: AppState
    let suggestion: Suggestion
    @State private var name = ""

    var body: some View {
        HStack(spacing: 8) {
            if let image = NSImage(contentsOf: suggestion.url) {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 44, height: 32)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .onTapGesture { NSWorkspace.shared.open(suggestion.url) }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(suggestion.url.lastPathComponent)
                    .font(.caption2)
                    .strikethrough()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                if suggestion.isAnalyzing {
                    HStack(spacing: 4) {
                        ProgressView().controlSize(.mini)
                        Text("Reading…").font(.caption).foregroundStyle(.secondary)
                    }
                } else {
                    TextField("name", text: $name)
                        .font(.caption.monospaced())
                        .textFieldStyle(.plain)
                        .onChange(of: name) { _, new in state.updateName(suggestion, to: new) }
                }
            }
            Spacer(minLength: 4)
            Button { state.accept(suggestion) } label: { Image(systemName: "checkmark.circle.fill") }
                .buttonStyle(.borderless)
                .foregroundStyle(.green)
                .disabled(suggestion.isAnalyzing)
            Button { state.skip(suggestion) } label: { Image(systemName: "xmark.circle") }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
        }
        .padding(6)
        .background(RoundedRectangle(cornerRadius: 6).fill(.quaternary.opacity(0.5)))
        .onAppear { name = suggestion.proposedName }
        .onChange(of: suggestion.proposedName) { _, new in if name != new { name = new } }
    }
}
