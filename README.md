<div align="center">

<img src="Resources/AppIcon.png" alt="Broom icon" width="128">

# Broom

**One click. Messy Desktop → clean.**
Sorts your Desktop and Downloads into folders, and names your screenshots by what's in them.
AI runs 100% on your Mac. No API key. No cloud. Free and open source.

<img src="docs/demo.gif" alt="Broom demo: a messy Desktop cleaned up in one click, then duplicates removed" width="720">

</div>

---

## Why

Your Desktop is 200 icons deep. Downloads is worse. Screenshots are all called `Screenshot 2026-… at 14.33.21.png`.

Broom lives in your menu bar. Click **Clean up Desktop** and everything goes into **one folder**, sorted:

```
Desktop/
└── Tidied/
    ├── Screenshots/     apple-invoice-2026-12-02.png, …
    ├── Documents/       contract.pdf, report.docx, notes.md
    ├── Images/          photo.jpg, …
    ├── Spreadsheets/    budget.xlsx
    ├── Archives/        archive.zip
    ├── Installers/      Telegram.dmg
    └── …
```

Didn't like it? **Undo** puts every file back where it was.

## Features

- 🧹 **One-click cleanup** for Desktop and Downloads, all collected into a single folder
- 📁 **Any folder**: "Clean up another folder…" works on Documents, a USB drive, anything (Broom refuses system and home folders). Picked folders stay in the menu as their own buttons
- ⏰ **Auto-tidy**: every hour, files untouched for a day, a week or a month leave Desktop and Downloads on their own. Folders are never moved, you get a notification, and undo still works
- 👀 **Preview first**: see what goes where, untick any category, then tidy
- 🗑️ **Find duplicates**: exact copies (`report (1).pdf`, `video (2).mp4`…) matched byte for byte, shows how much space you get back, moves extras to the Trash
- ↩️ **Undo** the whole cleanup (or duplicate removal) in one click
- 🛡️ **Safe by default**: your folders, apps, shortcuts, files still downloading and files saved in the last 30 seconds are left alone. Even with "Also move folders" on, code projects (anything with `.git`, `package.json`, `Package.swift`, an Xcode project…) stay where they are, and the preview tells you what was left in place
- 🚀 **Open at login**, so it's always in your menu bar
- 🧠 **Smart screenshot names**: `Screenshot … 10.01.11.png` → `apple-invoice-2026-12-02.png`, using Apple's on-device model (Apple Intelligence) or on-device OCR
- 🌍 **Speaks your Mac's language**: English, Русский, Українська, Deutsch, Français, Español, Português (Brasil), Italiano, Türkçe, Polski, 简体中文, 日本語, 한국어. Menus, notifications and folder names follow the language macOS shows you

## Install

> Requires macOS 26 (Tahoe) on Apple Silicon. Smarter names need Apple Intelligence turned on (System Settings → Apple Intelligence & Siri).

**Download**

1. Download **[Broom.zip](https://github.com/Amirkapasov/broom/releases/latest/download/Broom.zip)** from the [latest release](https://github.com/Amirkapasov/broom/releases/latest).
2. Unzip it and drag **Broom.app** into **Applications**.
3. Broom isn't signed with a paid Apple Developer ID yet, so macOS blocks it the first time. Allow it once, either way:
   - Open Broom, close the warning, then go to **System Settings → Privacy & Security** and click **Open Anyway**, or
   - run this in Terminal:
     ```bash
     xattr -dr com.apple.quarantine /Applications/Broom.app
     ```
4. Look for ✨ in your menu bar.

**Build from source**

```bash
git clone https://github.com/Amirkapasov/broom.git
cd broom
./scripts/bundle.sh
open build/Broom.app
```

A signed, notarized build and a Homebrew cask are coming soon.

## Try it from the terminal

See what Broom would do, without moving or renaming anything:

```bash
swift run Broom --plan ~/Desktop
swift run Broom --dupes
swift run Broom --suggest ~/Desktop/Screenshot*.png
```

## How it works

- **Cleanup** sorts by file type (and spots screenshots even after they are renamed), moves into `<folder>/Tidied/<Category>/`, never overwrites a file, and logs every move so it can be undone.
- **Duplicates**: files are grouped by size, then by SHA-256 of their content. The original (no `(1)`/`copy` in the name, oldest) stays; copies go to the Trash, never deleted outright. Only loose files in Desktop/Downloads and Broom's own category folders are checked, never your project folders.
- **Screenshot names**: Vision OCR reads the text, the biggest text on screen is treated as the title, and Apple's on-device model (if Apple Intelligence is on) turns it into a 2–6 word name.

## Roadmap

- [ ] Sort by meaning, not just type (e.g. "Study", "Taxes", "Travel") with the on-device model
- [ ] Rename PDFs and documents
- [x] Auto-clean on a schedule
- [x] Custom folders
- [ ] Homebrew cask, signed and notarized release
- [x] Launch at login

## Development

```bash
swift build                 # build
./scripts/test.sh           # run the tests (works with just the Command Line Tools)
./scripts/bundle.sh         # build Broom.app into ./build
swift scripts/icon/make-icon.swift   # redraw the app icon
python3 scripts/l10n/translations.py # regenerate translations after editing them
./scripts/demo/make-demo.sh          # re-render the demo GIF and promo video
```

## Contributing

Issues and PRs are welcome. Translations were written without native-speaker review yet, so fixes to `scripts/l10n/translations.py` are especially appreciated. If Broom saved you from screenshot chaos, a ⭐ helps others find it.

## License

MIT
