import Foundation

/// Broom's language and the names of the folders it creates.
///
/// The interface text lives in Resources/Localizations (Localizable.strings / .stringsdict). Folder names
/// live here instead, because Broom must recognise its own folders in *every* language: if the system
/// language changes, yesterday's "Разобрано" is still Broom's and must never be tidied into today's "Tidied".
enum Language {
    /// Every language Broom ships, all of which macOS itself is available in.
    static let supported = ["en", "ru", "uk", "de", "fr", "es", "pt-BR", "it", "tr", "pl", "zh-Hans", "ja", "ko"]

    /// Same choice macOS makes: the first of the user's preferred languages that Broom speaks.
    /// e.g. ["kk-KZ", "ru-KZ"] → "ru", the language the user's Finder is actually showing.
    static let current = pick(from: Locale.preferredLanguages)

    static func pick(from preferred: [String]) -> String {
        Bundle.preferredLocalizations(from: supported, forPreferences: preferred).first ?? "en"
    }

    /// The name Finder shows for a folder, e.g. "Рабочий стол" for ~/Desktop on a Russian system.
    static func displayName(of url: URL) -> String {
        FileManager.default.displayName(atPath: url.path)
    }
}

extension Category {
    /// [tidy folder, then one name per category in `Category.allCases` order]
    private static let names: [String: [String]] = [
        "en": ["Tidied", "Screenshots", "Images", "Videos", "Audio", "Documents", "Spreadsheets", "Presentations",
               "Archives", "Installers", "Code", "Folders", "Other"],
        "ru": ["Разобрано", "Скриншоты", "Изображения", "Видео", "Аудио", "Документы", "Таблицы", "Презентации",
               "Архивы", "Установщики", "Код", "Папки", "Другое"],
        "uk": ["Розібрано", "Знімки екрана", "Зображення", "Відео", "Аудіо", "Документи", "Таблиці", "Презентації",
               "Архіви", "Інсталятори", "Код", "Папки", "Інше"],
        "de": ["Aufgeräumt", "Bildschirmfotos", "Bilder", "Videos", "Audio", "Dokumente", "Tabellen", "Präsentationen",
               "Archive", "Installer", "Code", "Ordner", "Sonstiges"],
        "fr": ["Rangé", "Captures d’écran", "Images", "Vidéos", "Audio", "Documents", "Tableurs", "Présentations",
               "Archives", "Installeurs", "Code", "Dossiers", "Autres"],
        "es": ["Ordenado", "Capturas de pantalla", "Imágenes", "Vídeos", "Audio", "Documentos", "Hojas de cálculo",
               "Presentaciones", "Archivos comprimidos", "Instaladores", "Código", "Carpetas", "Otros"],
        "pt-BR": ["Organizado", "Capturas de tela", "Imagens", "Vídeos", "Áudio", "Documentos", "Planilhas",
                  "Apresentações", "Arquivos compactados", "Instaladores", "Código", "Pastas", "Outros"],
        "it": ["Riordinato", "Istantanee schermo", "Immagini", "Video", "Audio", "Documenti", "Fogli di calcolo",
               "Presentazioni", "Archivi", "Programmi di installazione", "Codice", "Cartelle", "Altro"],
        "tr": ["Düzenlendi", "Ekran Görüntüleri", "Görseller", "Videolar", "Ses", "Belgeler", "Tablolar", "Sunumlar",
               "Arşivler", "Yükleyiciler", "Kod", "Klasörler", "Diğer"],
        "pl": ["Uporządkowane", "Zrzuty ekranu", "Obrazy", "Wideo", "Audio", "Dokumenty", "Arkusze", "Prezentacje",
               "Archiwa", "Instalatory", "Kod", "Foldery", "Inne"],
        "zh-Hans": ["已整理", "截屏", "图片", "视频", "音频", "文稿", "表格", "演示文稿", "压缩包", "安装器", "代码", "文件夹", "其他"],
        "ja": ["整理済み", "スクリーンショット", "画像", "ビデオ", "オーディオ", "書類", "スプレッドシート", "プレゼンテーション",
               "アーカイブ", "インストーラ", "コード", "フォルダ", "その他"],
        "ko": ["정리됨", "스크린샷", "이미지", "비디오", "오디오", "문서", "스프레드시트", "프레젠테이션", "압축 파일",
               "설치 프로그램", "코드", "폴더", "기타"],
    ]

    private static func table(_ language: String) -> [String] { names[language] ?? names["en"]! }

    /// Folder name inside the tidy folder, in Broom's language.
    var folderName: String { folderName(in: Language.current) }

    func folderName(in language: String) -> String {
        Self.table(language)[Self.allCases.firstIndex(of: self)! + 1]
    }

    /// Kept for the demo renderer, which picks Russian or English captions.
    static var russian: Bool { Language.current == "ru" }

    static func tidyFolderName(in language: String) -> String { table(language)[0] }

    /// The tidy folder's name in every language.
    static let allTidyFolderNames: Set<String> = Set(Language.supported.map(tidyFolderName(in:)))

    /// Every folder name Broom has ever used, in every language.
    static let allFolderNames: Set<String> = Set(names.values.joined())
}
