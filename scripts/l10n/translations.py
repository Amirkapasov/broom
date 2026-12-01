#!/usr/bin/env python3
"""Broom's interface translations: the single source for Resources/Localizations/*.lproj.

Run `python3 scripts/l10n/translations.py` after editing. It writes Localizable.strings (plain
strings) and Localizable.stringsdict (strings with a count, so "1 file / 2 files / 5 файлов" agree)
for every language, then checks that every language has every key with the same placeholders.

Keys are the English text exactly as the code builds it: a number becomes %lld, text becomes %@.
Folder names are not here: they live in Sources/Broom/FolderNames.swift.
"""
import os
import plistlib
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "Resources", "Localizations")

# ---------------------------------------------------------------- plain strings
KEYS = [
    "OCR mode", "Apple Intelligence", "Clean up Desktop", "Clean up Downloads", "Clean up %@", "Show in Finder",
    "Forget This Folder", "Clean up another folder…", "Find duplicates", "Also move folders",
    "Auto-tidy files untouched for", "Desktop and Downloads, checked every hour. Folders are never moved.",
    "Screenshot names", "All named ✓", "Suggested names", "Rename all %lld", "Recent", "Undo last (%lld)", "Undo",
    "Auto-name new screenshots", "Open at login", "Quit", "clean ✨", "Everything goes into one folder: %@/%@",
    "Cancel", "You can undo this in one click.",
    "Same content, byte for byte. The original stays, copies go to the Trash.", "Move %lld to Trash",
    "Files go to the Trash, not deleted. You can undo in one click.", "Left in place: %@",
    "Left in place: %@ and %lld more", "code project", "Broom's own folder", "Reading…", "name",
    "1 day", "1 week", "1 month", "No duplicates found ✨", "Freed %@ 🎉", "Couldn't move to Trash: %lld",
    "Couldn't rename %@: %@", "Couldn't put back: %@", "Couldn't change Open at login: %@", "Not moved (%lld): %@",
    "Untouched for %@, now in %@. Open Broom to undo.", "Clean Up",
    "Pick a folder. Broom shows what it would move before anything happens.",
    "Broom won't tidy %@: it's a system or home folder.",
    "OCR mode (Mac not eligible for Apple Intelligence)", "OCR mode (turn on Apple Intelligence for smarter names)",
    "OCR mode (Apple model is still downloading)",
]

T = {
"ru": [
    "Режим OCR", "Apple Intelligence", "Убрать рабочий стол", "Убрать Загрузки", "Убрать «%@»", "Показать в Finder",
    "Забыть эту папку", "Убрать другую папку…", "Найти дубликаты", "Переносить и папки",
    "Убирать файлы старше", "Рабочий стол и Загрузки, проверка раз в час. Папки не переносятся.",
    "Имена скриншотов", "Все названы ✓", "Предложенные имена", "Переименовать все (%lld)", "Недавние",
    "Отменить последнее (%lld)", "Отменить", "Называть новые скриншоты автоматически", "Открывать при входе",
    "Выйти", "чисто ✨", "Всё попадёт в одну папку: %@/%@", "Отмена", "Это можно отменить одной кнопкой.",
    "Содержимое совпадает байт в байт. Оригинал остаётся, копии уходят в Корзину.", "В Корзину: %lld",
    "Файлы уходят в Корзину, а не удаляются. Можно отменить одной кнопкой.", "Оставлено на месте: %@",
    "Оставлено на месте: %@ и ещё %lld", "проект с кодом", "папка Broom", "Читаю…", "имя",
    "1 дня", "1 недели", "1 месяца", "Дубликатов нет ✨", "Освобождено %@ 🎉",
    "Не удалось переместить в Корзину: %lld", "Не удалось переименовать %@: %@", "Не удалось вернуть: %@",
    "Не удалось изменить «Открывать при входе»: %@", "Не перенесено (%lld): %@",
    "Не трогали дольше %@, теперь в «%@». Откройте Broom, чтобы отменить.", "Убрать",
    "Выберите папку. Broom сначала покажет, что и куда переместит.",
    "Broom не убирает %@: это системная или домашняя папка.",
    "Режим OCR (Mac не поддерживает Apple Intelligence)", "Режим OCR (включите Apple Intelligence для умных имён)",
    "Режим OCR (модель Apple ещё загружается)",
],
"uk": [
    "Режим OCR", "Apple Intelligence", "Прибрати робочий стіл", "Прибрати Завантаження", "Прибрати «%@»",
    "Показати у Finder", "Забути цю папку", "Прибрати іншу папку…", "Знайти дублікати", "Переносити й папки",
    "Прибирати файли, старші за", "Робочий стіл і Завантаження, перевірка щогодини. Папки не переносяться.",
    "Назви знімків", "Усі названо ✓", "Запропоновані назви", "Перейменувати всі (%lld)", "Нещодавні",
    "Скасувати останнє (%lld)", "Скасувати", "Автоматично називати нові знімки", "Відкривати під час входу",
    "Вийти", "чисто ✨", "Усе потрапить в одну папку: %@/%@", "Скасувати", "Це можна скасувати однією кнопкою.",
    "Вміст збігається байт у байт. Оригінал лишається, копії йдуть у Смітник.", "У Смітник: %lld",
    "Файли йдуть у Смітник, а не видаляються. Можна скасувати однією кнопкою.", "Залишено на місці: %@",
    "Залишено на місці: %@ і ще %lld", "проєкт із кодом", "папка Broom", "Читаю…", "назва",
    "1 день", "1 тиждень", "1 місяць", "Дублікатів немає ✨", "Звільнено %@ 🎉",
    "Не вдалося перемістити у Смітник: %lld", "Не вдалося перейменувати %@: %@", "Не вдалося повернути: %@",
    "Не вдалося змінити «Відкривати під час входу»: %@", "Не перенесено (%lld): %@",
    "Не змінювались понад %@, тепер у «%@». Відкрийте Broom, щоб скасувати.", "Прибрати",
    "Виберіть папку. Broom спершу покаже, що й куди перемістить.",
    "Broom не прибирає %@: це системна або домашня папка.",
    "Режим OCR (Mac не підтримує Apple Intelligence)", "Режим OCR (увімкніть Apple Intelligence для розумних назв)",
    "Режим OCR (модель Apple ще завантажується)",
],
"de": [
    "OCR-Modus", "Apple Intelligence", "Schreibtisch aufräumen", "Downloads aufräumen", "„%@“ aufräumen",
    "Im Finder zeigen", "Ordner vergessen", "Anderen Ordner aufräumen …", "Duplikate finden",
    "Auch Ordner verschieben", "Dateien automatisch aufräumen nach",
    "Schreibtisch und Downloads, stündlich geprüft. Ordner werden nie verschoben.", "Bildschirmfoto-Namen",
    "Alle benannt ✓", "Vorgeschlagene Namen", "Alle umbenennen (%lld)", "Zuletzt", "Letztes widerrufen (%lld)",
    "Widerrufen", "Neue Bildschirmfotos automatisch benennen", "Beim Anmelden öffnen", "Beenden", "aufgeräumt ✨",
    "Alles kommt in einen Ordner: %@/%@", "Abbrechen", "Mit einem Klick widerrufbar.",
    "Gleicher Inhalt, Byte für Byte. Das Original bleibt, Kopien kommen in den Papierkorb.",
    "%lld in den Papierkorb", "Dateien kommen in den Papierkorb und werden nicht gelöscht. Mit einem Klick widerrufbar.",
    "Bleibt, wo es ist: %@", "Bleibt, wo es ist: %@ und %lld weitere", "Code-Projekt", "Broom-Ordner",
    "Wird gelesen …", "Name", "1 Tag", "1 Woche", "1 Monat", "Keine Duplikate gefunden ✨", "%@ freigegeben 🎉",
    "In den Papierkorb verschieben fehlgeschlagen: %lld", "%@ konnte nicht umbenannt werden: %@",
    "Konnte nicht zurückgelegt werden: %@", "„Beim Anmelden öffnen“ konnte nicht geändert werden: %@",
    "Nicht verschoben (%lld): %@", "Seit %@ unberührt, jetzt in „%@“. Zum Widerrufen Broom öffnen.", "Aufräumen",
    "Wähle einen Ordner. Broom zeigt zuerst, was verschoben würde.",
    "Broom räumt %@ nicht auf: Das ist ein System- oder Benutzerordner.",
    "OCR-Modus (Mac unterstützt Apple Intelligence nicht)", "OCR-Modus (Apple Intelligence für bessere Namen aktivieren)",
    "OCR-Modus (Apple-Modell wird noch geladen)",
],
"fr": [
    "Mode OCR", "Apple Intelligence", "Ranger le bureau", "Ranger les Téléchargements", "Ranger « %@ »",
    "Afficher dans le Finder", "Oublier ce dossier", "Ranger un autre dossier…", "Trouver les doublons",
    "Déplacer aussi les dossiers", "Ranger auto. les fichiers inactifs depuis",
    "Bureau et Téléchargements, vérifiés toutes les heures. Les dossiers ne sont jamais déplacés.",
    "Noms des captures", "Toutes nommées ✓", "Noms proposés", "Tout renommer (%lld)", "Récent",
    "Annuler le dernier (%lld)", "Annuler", "Nommer automatiquement les nouvelles captures", "Ouvrir à la connexion",
    "Quitter", "rangé ✨", "Tout va dans un seul dossier : %@/%@", "Annuler", "Annulable en un clic.",
    "Contenu identique, octet par octet. L’original reste, les copies vont à la corbeille.",
    "Mettre %lld à la corbeille", "Les fichiers vont à la corbeille, ils ne sont pas supprimés. Annulable en un clic.",
    "Laissé en place : %@", "Laissé en place : %@ et %lld autres", "projet de code", "dossier de Broom",
    "Lecture…", "nom", "1 jour", "1 semaine", "1 mois", "Aucun doublon ✨", "%@ libérés 🎉",
    "Impossible de mettre à la corbeille : %lld", "Impossible de renommer %@ : %@", "Impossible de remettre : %@",
    "Impossible de modifier « Ouvrir à la connexion » : %@", "Non déplacés (%lld) : %@",
    "Inactifs depuis %@, maintenant dans « %@ ». Ouvrez Broom pour annuler.", "Ranger",
    "Choisissez un dossier. Broom montre d’abord ce qu’il déplacerait.",
    "Broom ne range pas %@ : c’est un dossier système ou personnel.",
    "Mode OCR (ce Mac ne prend pas en charge Apple Intelligence)",
    "Mode OCR (activez Apple Intelligence pour de meilleurs noms)",
    "Mode OCR (le modèle Apple est en cours de téléchargement)",
],
"es": [
    "Modo OCR", "Apple Intelligence", "Ordenar el escritorio", "Ordenar Descargas", "Ordenar «%@»",
    "Mostrar en Finder", "Olvidar esta carpeta", "Ordenar otra carpeta…", "Buscar duplicados",
    "Mover también carpetas", "Ordenar archivos sin tocar durante",
    "Escritorio y Descargas, cada hora. Las carpetas nunca se mueven.", "Nombres de capturas",
    "Todas con nombre ✓", "Nombres sugeridos", "Renombrar todas (%lld)", "Reciente", "Deshacer lo último (%lld)",
    "Deshacer", "Nombrar automáticamente las capturas nuevas", "Abrir al iniciar sesión", "Salir", "ordenado ✨",
    "Todo va a una sola carpeta: %@/%@", "Cancelar", "Se puede deshacer con un clic.",
    "Mismo contenido, byte a byte. El original se queda; las copias van a la Papelera.",
    "Mover %lld a la Papelera", "Los archivos van a la Papelera, no se eliminan. Se puede deshacer con un clic.",
    "Se queda en su sitio: %@", "Se queda en su sitio: %@ y %lld más", "proyecto de código", "carpeta de Broom",
    "Leyendo…", "nombre", "1 día", "1 semana", "1 mes", "No hay duplicados ✨", "%@ liberados 🎉",
    "No se pudo mover a la Papelera: %lld", "No se pudo renombrar %@: %@", "No se pudo devolver: %@",
    "No se pudo cambiar «Abrir al iniciar sesión»: %@", "Sin mover (%lld): %@",
    "Sin tocar durante %@, ahora en «%@». Abre Broom para deshacer.", "Ordenar",
    "Elige una carpeta. Broom primero muestra lo que movería.",
    "Broom no ordena %@: es una carpeta del sistema o de inicio.",
    "Modo OCR (este Mac no es compatible con Apple Intelligence)",
    "Modo OCR (activa Apple Intelligence para nombres más listos)",
    "Modo OCR (el modelo de Apple aún se está descargando)",
],
"pt-BR": [
    "Modo OCR", "Apple Intelligence", "Organizar a Mesa", "Organizar Downloads", "Organizar “%@”",
    "Mostrar no Finder", "Esquecer esta pasta", "Organizar outra pasta…", "Encontrar duplicados",
    "Mover pastas também", "Organizar arquivos sem uso há",
    "Mesa e Downloads, verificados a cada hora. Pastas nunca são movidas.", "Nomes de capturas",
    "Todas nomeadas ✓", "Nomes sugeridos", "Renomear todas (%lld)", "Recentes", "Desfazer último (%lld)",
    "Desfazer", "Nomear novas capturas automaticamente", "Abrir ao iniciar sessão", "Sair", "organizado ✨",
    "Tudo vai para uma pasta: %@/%@", "Cancelar", "Dá para desfazer com um clique.",
    "Mesmo conteúdo, byte a byte. O original fica; as cópias vão para o Lixo.", "Mover %lld para o Lixo",
    "Os arquivos vão para o Lixo, não são apagados. Dá para desfazer com um clique.", "Ficou no lugar: %@",
    "Ficou no lugar: %@ e mais %lld", "projeto de código", "pasta do Broom", "Lendo…", "nome",
    "1 dia", "1 semana", "1 mês", "Nenhum duplicado ✨", "%@ liberados 🎉",
    "Não foi possível mover para o Lixo: %lld", "Não foi possível renomear %@: %@", "Não foi possível devolver: %@",
    "Não foi possível alterar “Abrir ao iniciar sessão”: %@", "Não movidos (%lld): %@",
    "Sem uso há %@, agora em “%@”. Abra o Broom para desfazer.", "Organizar",
    "Escolha uma pasta. O Broom mostra antes o que vai mover.",
    "O Broom não organiza %@: é uma pasta do sistema ou de início.",
    "Modo OCR (este Mac não é compatível com o Apple Intelligence)",
    "Modo OCR (ative o Apple Intelligence para nomes melhores)",
    "Modo OCR (o modelo da Apple ainda está sendo baixado)",
],
"it": [
    "Modalità OCR", "Apple Intelligence", "Riordina la scrivania", "Riordina Download", "Riordina «%@»",
    "Mostra nel Finder", "Dimentica questa cartella", "Riordina un’altra cartella…", "Trova duplicati",
    "Sposta anche le cartelle", "Riordina i file inutilizzati da",
    "Scrivania e Download, controllati ogni ora. Le cartelle non vengono mai spostate.", "Nomi delle istantanee",
    "Tutte con nome ✓", "Nomi suggeriti", "Rinomina tutte (%lld)", "Recenti", "Annulla l’ultima (%lld)",
    "Annulla", "Dai nomi automatici alle nuove istantanee", "Apri al login", "Esci", "in ordine ✨",
    "Tutto finisce in una cartella: %@/%@", "Annulla", "Si può annullare con un clic.",
    "Stesso contenuto, byte per byte. L’originale resta, le copie vanno nel Cestino.", "Sposta %lld nel Cestino",
    "I file vanno nel Cestino, non vengono eliminati. Si può annullare con un clic.", "Lasciato al suo posto: %@",
    "Lasciato al suo posto: %@ e altri %lld", "progetto di codice", "cartella di Broom", "Lettura…", "nome",
    "1 giorno", "1 settimana", "1 mese", "Nessun duplicato ✨", "%@ liberati 🎉",
    "Impossibile spostare nel Cestino: %lld", "Impossibile rinominare %@: %@", "Impossibile ripristinare: %@",
    "Impossibile modificare «Apri al login»: %@", "Non spostati (%lld): %@",
    "Inutilizzati da %@, ora in «%@». Apri Broom per annullare.", "Riordina",
    "Scegli una cartella. Broom mostra prima cosa sposterebbe.",
    "Broom non riordina %@: è una cartella di sistema o la cartella Inizio.",
    "Modalità OCR (questo Mac non supporta Apple Intelligence)",
    "Modalità OCR (attiva Apple Intelligence per nomi migliori)",
    "Modalità OCR (il modello Apple è ancora in download)",
],
"tr": [
    "OCR modu", "Apple Intelligence", "Masaüstünü düzenle", "İndirilenleri düzenle", "“%@” klasörünü düzenle",
    "Finder’da göster", "Bu klasörü unut", "Başka bir klasörü düzenle…", "Kopyaları bul", "Klasörleri de taşı",
    "Şu süredir dokunulmayan dosyaları düzenle:", "Masaüstü ve İndirilenler, saatte bir. Klasörler asla taşınmaz.",
    "Ekran görüntüsü adları", "Hepsi adlandırıldı ✓", "Önerilen adlar", "Tümünü yeniden adlandır (%lld)", "Son",
    "Sonuncuyu geri al (%lld)", "Geri al", "Yeni ekran görüntülerini otomatik adlandır", "Girişte aç", "Çık",
    "temiz ✨", "Her şey tek bir klasöre gider: %@/%@", "Vazgeç", "Tek tıkla geri alınabilir.",
    "İçerik bayt bayt aynı. Orijinal kalır, kopyalar Çöp Sepeti’ne gider.", "%lld öğeyi Çöp Sepeti’ne taşı",
    "Dosyalar silinmez, Çöp Sepeti’ne gider. Tek tıkla geri alınabilir.", "Yerinde bırakıldı: %@",
    "Yerinde bırakıldı: %@ ve %lld tane daha", "kod projesi", "Broom klasörü", "Okunuyor…", "ad",
    "1 gün", "1 hafta", "1 ay", "Kopya bulunamadı ✨", "%@ boşaltıldı 🎉", "Çöp Sepeti’ne taşınamadı: %lld",
    "%@ yeniden adlandırılamadı: %@", "Geri konamadı: %@", "“Girişte aç” değiştirilemedi: %@",
    "Taşınmadı (%lld): %@", "%@ dokunulmamıştı, artık “%@” içinde. Geri almak için Broom’u açın.", "Düzenle",
    "Bir klasör seçin. Broom önce neyi taşıyacağını gösterir.",
    "Broom %@ klasörünü düzenlemez: bu bir sistem ya da ev klasörü.",
    "OCR modu (bu Mac Apple Intelligence’ı desteklemiyor)",
    "OCR modu (daha akıllı adlar için Apple Intelligence’ı açın)", "OCR modu (Apple modeli hâlâ indiriliyor)",
],
"pl": [
    "Tryb OCR", "Apple Intelligence", "Posprzątaj biurko", "Posprzątaj Pobrane", "Posprzątaj „%@”",
    "Pokaż w Finderze", "Zapomnij ten folder", "Posprzątaj inny folder…", "Znajdź duplikaty",
    "Przenoś też foldery", "Sprzątaj pliki nieużywane od",
    "Biurko i Pobrane, co godzinę. Foldery nigdy nie są przenoszone.", "Nazwy zrzutów ekranu",
    "Wszystkie nazwane ✓", "Proponowane nazwy", "Zmień nazwy wszystkich (%lld)", "Ostatnie",
    "Cofnij ostatnie (%lld)", "Cofnij", "Automatycznie nazywaj nowe zrzuty", "Otwieraj przy logowaniu", "Zakończ",
    "czysto ✨", "Wszystko trafi do jednego folderu: %@/%@", "Anuluj", "Można to cofnąć jednym kliknięciem.",
    "Ta sama zawartość, bajt w bajt. Oryginał zostaje, kopie trafiają do kosza.", "Przenieś do kosza: %lld",
    "Pliki trafiają do kosza, nie są usuwane. Można to cofnąć jednym kliknięciem.", "Zostawione na miejscu: %@",
    "Zostawione na miejscu: %@ i jeszcze %lld", "projekt z kodem", "folder Broom", "Odczytywanie…", "nazwa",
    "1 dnia", "1 tygodnia", "1 miesiąca", "Brak duplikatów ✨", "Zwolniono %@ 🎉",
    "Nie udało się przenieść do kosza: %lld", "Nie udało się zmienić nazwy %@: %@", "Nie udało się przywrócić: %@",
    "Nie udało się zmienić „Otwieraj przy logowaniu”: %@", "Nie przeniesiono (%lld): %@",
    "Nieużywane od %@, teraz w „%@”. Otwórz Broom, aby cofnąć.", "Posprzątaj",
    "Wybierz folder. Broom najpierw pokaże, co przeniesie.", "Broom nie sprząta %@: to folder systemowy lub domowy.",
    "Tryb OCR (ten Mac nie obsługuje Apple Intelligence)",
    "Tryb OCR (włącz Apple Intelligence, aby uzyskać lepsze nazwy)", "Tryb OCR (model Apple wciąż się pobiera)",
],
"zh-Hans": [
    "OCR 模式", "Apple 智能", "整理桌面", "整理下载", "整理“%@”", "在访达中显示", "忘记此文件夹", "整理其他文件夹…",
    "查找重复项", "同时移动文件夹", "自动整理未动过的文件，时长超过", "桌面和下载，每小时检查一次。从不移动文件夹。",
    "截屏名称", "已全部命名 ✓", "建议的名称", "全部重命名（%lld）", "最近", "撤销上次（%lld）", "撤销",
    "自动命名新截屏", "登录时打开", "退出", "已整洁 ✨", "全部放入一个文件夹：%@/%@", "取消", "一键即可撤销。",
    "内容逐字节相同。保留原件，副本移到废纸篓。", "将 %lld 项移到废纸篓", "文件会移到废纸篓，不会被删除。一键即可撤销。",
    "保留在原处：%@", "保留在原处：%@ 等 %lld 项", "代码项目", "Broom 文件夹", "正在读取…", "名称",
    "1 天", "1 周", "1 个月", "未找到重复项 ✨", "已释放 %@ 🎉", "无法移到废纸篓：%lld", "无法重命名 %@：%@",
    "无法放回：%@", "无法更改“登录时打开”：%@", "未移动（%lld）：%@", "超过 %@ 未动过，现已放入“%@”。打开 Broom 可撤销。",
    "整理", "选择一个文件夹。Broom 会先显示将要移动的内容。", "Broom 不会整理 %@：这是系统或个人文件夹。",
    "OCR 模式（此 Mac 不支持 Apple 智能）", "OCR 模式（打开 Apple 智能可获得更好的名称）", "OCR 模式（Apple 模型仍在下载）",
],
"ja": [
    "OCRモード", "Apple Intelligence", "デスクトップを整理", "ダウンロードを整理", "“%@”を整理", "Finderに表示",
    "このフォルダを忘れる", "ほかのフォルダを整理…", "重複を検索", "フォルダも移動", "触れていない期間で自動整理：",
    "デスクトップとダウンロードを1時間ごとに確認。フォルダは移動しません。", "スクリーンショット名", "すべて命名済み ✓",
    "提案された名前", "すべて名称変更（%lld）", "最近", "直前を取り消す（%lld）", "取り消す",
    "新しいスクリーンショットに自動で名前を付ける", "ログイン時に開く", "終了", "整理済み ✨", "すべて1つのフォルダへ：%@/%@",
    "キャンセル", "ワンクリックで取り消せます。", "内容がバイト単位で一致。元のファイルは残り、コピーはゴミ箱へ。",
    "%lld項目をゴミ箱へ", "ファイルは削除されず、ゴミ箱に入ります。ワンクリックで取り消せます。", "そのまま残した項目：%@",
    "そのまま残した項目：%@ ほか%lld件", "コードプロジェクト", "Broomのフォルダ", "読み取り中…", "名前",
    "1日", "1週間", "1か月", "重複は見つかりませんでした ✨", "%@を解放 🎉", "ゴミ箱に移動できませんでした：%lld",
    "%@の名前を変更できませんでした：%@", "元に戻せませんでした：%@", "“ログイン時に開く”を変更できませんでした：%@",
    "移動しなかった項目（%lld）：%@", "%@触れていないファイルを“%@”に移動しました。取り消すにはBroomを開いてください。",
    "整理", "フォルダを選んでください。Broomはまず移動する内容を表示します。",
    "Broomは%@を整理しません：システムまたはホームフォルダです。",
    "OCRモード（このMacはApple Intelligenceに対応していません）", "OCRモード（Apple Intelligenceをオンにするとより良い名前に）",
    "OCRモード（Appleのモデルをダウンロード中）",
],
"ko": [
    "OCR 모드", "Apple Intelligence", "데스크탑 정리", "다운로드 정리", "‘%@’ 정리", "Finder에서 보기", "이 폴더 잊기",
    "다른 폴더 정리…", "중복 항목 찾기", "폴더도 이동", "다음 기간 동안 손대지 않은 파일 자동 정리:",
    "데스크탑과 다운로드를 1시간마다 확인합니다. 폴더는 이동하지 않습니다.", "스크린샷 이름", "모두 이름 지정됨 ✓",
    "추천 이름", "모두 이름 변경(%lld)", "최근", "마지막 작업 실행 취소(%lld)", "실행 취소", "새 스크린샷 이름 자동 지정",
    "로그인 시 열기", "종료", "깨끗함 ✨", "모두 한 폴더로 이동: %@/%@", "취소", "클릭 한 번으로 실행 취소할 수 있습니다.",
    "내용이 바이트 단위로 같습니다. 원본은 남고 사본은 휴지통으로 갑니다.", "%lld개를 휴지통으로 이동",
    "파일은 삭제되지 않고 휴지통으로 갑니다. 클릭 한 번으로 실행 취소할 수 있습니다.", "그대로 둔 항목: %@",
    "그대로 둔 항목: %@ 외 %lld개", "코드 프로젝트", "Broom 폴더", "읽는 중…", "이름", "1일", "1주", "1개월",
    "중복 항목이 없습니다 ✨", "%@ 확보 🎉", "휴지통으로 이동하지 못함: %lld", "%@의 이름을 변경하지 못함: %@",
    "되돌리지 못함: %@", "‘로그인 시 열기’를 변경하지 못함: %@", "이동하지 않음(%lld): %@",
    "%@ 동안 손대지 않은 파일을 ‘%@’(으)로 옮겼습니다. 실행 취소하려면 Broom을 여세요.", "정리",
    "폴더를 선택하세요. Broom이 먼저 이동할 항목을 보여 줍니다.", "Broom은 %@을(를) 정리하지 않습니다: 시스템 또는 홈 폴더입니다.",
    "OCR 모드(이 Mac은 Apple Intelligence를 지원하지 않음)", "OCR 모드(Apple Intelligence를 켜면 더 나은 이름 제공)",
    "OCR 모드(Apple 모델을 다운로드하는 중)",
],
}

# ---------------------------------------------------------------- strings with a count
# key -> (format around the counted part, {language: {plural category: counted part}}).
# The counted part is what changes with the number; "%@" in the format is a second argument.
PLURAL_KEYS = ["%lld items", "Name %lld screenshots", "Tidy %lld items", "%lld duplicates · %@",
               "Broom tidied %lld files", "Last auto-tidy: %lld files, %@"]

def slavic(one, few, many):
    return {"one": one, "few": few, "many": many, "other": few}

P = {
"en": [("%#@n@", {"one": "%lld item", "other": "%lld items"}),
       ("%#@n@", {"one": "Name %lld screenshot", "other": "Name %lld screenshots"}),
       ("%#@n@", {"one": "Tidy %lld item", "other": "Tidy %lld items"}),
       ("%#@n@ · %@", {"one": "%lld duplicate", "other": "%lld duplicates"}),
       ("%#@n@", {"one": "Broom tidied %lld file", "other": "Broom tidied %lld files"}),
       ("Last auto-tidy: %#@n@, %@", {"one": "%lld file", "other": "%lld files"})],
"ru": [("%#@n@", slavic("%lld элемент", "%lld элемента", "%lld элементов")),
       ("%#@n@", slavic("Назвать %lld скриншот", "Назвать %lld скриншота", "Назвать %lld скриншотов")),
       ("%#@n@", slavic("Убрать %lld элемент", "Убрать %lld элемента", "Убрать %lld элементов")),
       ("%#@n@ · %@", slavic("%lld дубликат", "%lld дубликата", "%lld дубликатов")),
       ("%#@n@", slavic("Broom убрал %lld файл", "Broom убрал %lld файла", "Broom убрал %lld файлов")),
       ("Последняя автоуборка: %#@n@, %@", slavic("%lld файл", "%lld файла", "%lld файлов"))],
"uk": [("%#@n@", slavic("%lld елемент", "%lld елементи", "%lld елементів")),
       ("%#@n@", slavic("Назвати %lld знімок", "Назвати %lld знімки", "Назвати %lld знімків")),
       ("%#@n@", slavic("Прибрати %lld елемент", "Прибрати %lld елементи", "Прибрати %lld елементів")),
       ("%#@n@ · %@", slavic("%lld дублікат", "%lld дублікати", "%lld дублікатів")),
       ("%#@n@", slavic("Broom прибрав %lld файл", "Broom прибрав %lld файли", "Broom прибрав %lld файлів")),
       ("Останнє автоприбирання: %#@n@, %@", slavic("%lld файл", "%lld файли", "%lld файлів"))],
"pl": [("%#@n@", slavic("%lld element", "%lld elementy", "%lld elementów")),
       ("%#@n@", slavic("Nazwij %lld zrzut", "Nazwij %lld zrzuty", "Nazwij %lld zrzutów")),
       ("%#@n@", slavic("Posprzątaj %lld element", "Posprzątaj %lld elementy", "Posprzątaj %lld elementów")),
       ("%#@n@ · %@", slavic("%lld duplikat", "%lld duplikaty", "%lld duplikatów")),
       ("%#@n@", slavic("Broom posprzątał %lld plik", "Broom posprzątał %lld pliki", "Broom posprzątał %lld plików")),
       ("Ostatnie sprzątanie: %#@n@, %@", slavic("%lld plik", "%lld pliki", "%lld plików"))],
"de": [("%#@n@", {"one": "%lld Objekt", "other": "%lld Objekte"}),
       ("%#@n@", {"one": "%lld Bildschirmfoto benennen", "other": "%lld Bildschirmfotos benennen"}),
       ("%#@n@", {"one": "%lld Objekt aufräumen", "other": "%lld Objekte aufräumen"}),
       ("%#@n@ · %@", {"one": "%lld Duplikat", "other": "%lld Duplikate"}),
       ("%#@n@", {"one": "Broom hat %lld Datei aufgeräumt", "other": "Broom hat %lld Dateien aufgeräumt"}),
       ("Zuletzt automatisch aufgeräumt: %#@n@, %@", {"one": "%lld Datei", "other": "%lld Dateien"})],
"fr": [("%#@n@", {"one": "%lld élément", "other": "%lld éléments"}),
       ("%#@n@", {"one": "Nommer %lld capture", "other": "Nommer %lld captures"}),
       ("%#@n@", {"one": "Ranger %lld élément", "other": "Ranger %lld éléments"}),
       ("%#@n@ · %@", {"one": "%lld doublon", "other": "%lld doublons"}),
       ("%#@n@", {"one": "Broom a rangé %lld fichier", "other": "Broom a rangé %lld fichiers"}),
       ("Dernier rangement auto : %#@n@, %@", {"one": "%lld fichier", "other": "%lld fichiers"})],
"es": [("%#@n@", {"one": "%lld elemento", "other": "%lld elementos"}),
       ("%#@n@", {"one": "Nombrar %lld captura", "other": "Nombrar %lld capturas"}),
       ("%#@n@", {"one": "Ordenar %lld elemento", "other": "Ordenar %lld elementos"}),
       ("%#@n@ · %@", {"one": "%lld duplicado", "other": "%lld duplicados"}),
       ("%#@n@", {"one": "Broom ordenó %lld archivo", "other": "Broom ordenó %lld archivos"}),
       ("Última limpieza automática: %#@n@, %@", {"one": "%lld archivo", "other": "%lld archivos"})],
"pt-BR": [("%#@n@", {"one": "%lld item", "other": "%lld itens"}),
          ("%#@n@", {"one": "Nomear %lld captura", "other": "Nomear %lld capturas"}),
          ("%#@n@", {"one": "Organizar %lld item", "other": "Organizar %lld itens"}),
          ("%#@n@ · %@", {"one": "%lld duplicado", "other": "%lld duplicados"}),
          ("%#@n@", {"one": "O Broom organizou %lld arquivo", "other": "O Broom organizou %lld arquivos"}),
          ("Última organização automática: %#@n@, %@", {"one": "%lld arquivo", "other": "%lld arquivos"})],
"it": [("%#@n@", {"one": "%lld elemento", "other": "%lld elementi"}),
       ("%#@n@", {"one": "Dai nome a %lld istantanea", "other": "Dai nome a %lld istantanee"}),
       ("%#@n@", {"one": "Riordina %lld elemento", "other": "Riordina %lld elementi"}),
       ("%#@n@ · %@", {"one": "%lld duplicato", "other": "%lld duplicati"}),
       ("%#@n@", {"one": "Broom ha riordinato %lld file", "other": "Broom ha riordinato %lld file"}),
       ("Ultimo riordino automatico: %#@n@, %@", {"one": "%lld file", "other": "%lld file"})],
"tr": [("%#@n@", {"other": "%lld öğe"}),
       ("%#@n@", {"other": "%lld ekran görüntüsünü adlandır"}),
       ("%#@n@", {"other": "%lld öğeyi düzenle"}),
       ("%#@n@ · %@", {"other": "%lld kopya"}),
       ("%#@n@", {"other": "Broom %lld dosyayı düzenledi"}),
       ("Son otomatik düzenleme: %#@n@, %@", {"other": "%lld dosya"})],
"zh-Hans": [("%#@n@", {"other": "%lld 项"}), ("%#@n@", {"other": "命名 %lld 张截屏"}),
            ("%#@n@", {"other": "整理 %lld 项"}), ("%#@n@ · %@", {"other": "%lld 个重复项"}),
            ("%#@n@", {"other": "Broom 整理了 %lld 个文件"}), ("上次自动整理：%#@n@，%@", {"other": "%lld 个文件"})],
"ja": [("%#@n@", {"other": "%lld項目"}), ("%#@n@", {"other": "%lld件のスクリーンショットに名前を付ける"}),
       ("%#@n@", {"other": "%lld項目を整理"}), ("%#@n@ · %@", {"other": "重複%lld件"}),
       ("%#@n@", {"other": "Broomが%lld個のファイルを整理しました"}), ("前回の自動整理：%#@n@、%@", {"other": "%lld個のファイル"})],
"ko": [("%#@n@", {"other": "%lld개 항목"}), ("%#@n@", {"other": "스크린샷 %lld개 이름 지정"}),
       ("%#@n@", {"other": "%lld개 항목 정리"}), ("%#@n@ · %@", {"other": "중복 %lld개"}),
       ("%#@n@", {"other": "Broom이 파일 %lld개를 정리했습니다"}), ("마지막 자동 정리: %#@n@, %@", {"other": "파일 %lld개"})],
}

LANGS = ["en"] + list(T.keys())
PLACEHOLDER = re.compile(r"%(?:lld|@)")


def escape(s):
    return s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def check():
    problems = []
    if set(LANGS) - set(P):
        problems.append(f"plural forms missing for {sorted(set(LANGS) - set(P))}")
    for lang, values in T.items():
        if len(values) != len(KEYS):
            problems.append(f"{lang}: {len(values)} strings, expected {len(KEYS)}")
            continue
        for key, value in zip(KEYS, values):
            if PLACEHOLDER.findall(key) != PLACEHOLDER.findall(value):
                problems.append(f"{lang}: placeholders differ\n    {key!r}\n    {value!r}")
    for lang, forms in P.items():
        if len(forms) != len(PLURAL_KEYS):
            problems.append(f"{lang}: {len(forms)} plural strings, expected {len(PLURAL_KEYS)}")
            continue
        for key, (fmt, variants) in zip(PLURAL_KEYS, forms):
            expected_tail = PLACEHOLDER.findall(key)[1:]          # what follows the count
            if PLACEHOLDER.findall(fmt.replace("%#@n@", "")) != expected_tail:
                problems.append(f"{lang}: format {fmt!r} doesn't match {key!r}")
            if "other" not in variants:
                problems.append(f"{lang}: {key!r} has no 'other' form")
            for form, text in variants.items():
                if text.count("%lld") != 1:
                    problems.append(f"{lang}: {key!r} [{form}] must contain %lld once")
    return problems


def write():
    for lang in LANGS:
        folder = os.path.join(OUT, f"{lang}.lproj")
        os.makedirs(folder, exist_ok=True)
        values = KEYS if lang == "en" else T[lang]
        lines = ["/* Generated by scripts/l10n/translations.py — edit that file, not this one. */", ""]
        lines += [f'"{escape(k)}" = "{escape(v)}";' for k, v in zip(KEYS, values)]
        with open(os.path.join(folder, "Localizable.strings"), "w", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
        plural = {}
        for key, (fmt, variants) in zip(PLURAL_KEYS, P[lang]):
            plural[key] = {"NSStringLocalizedFormatKey": fmt,
                           "n": {"NSStringFormatSpecTypeKey": "NSStringPluralRuleType",
                                 "NSStringFormatValueTypeKey": "lld", **variants}}
        with open(os.path.join(folder, "Localizable.stringsdict"), "wb") as f:
            plistlib.dump(plural, f)


if __name__ == "__main__":
    issues = check()
    if issues:
        print("Translation problems:\n  " + "\n  ".join(issues))
        sys.exit(1)
    write()
    print(f"Wrote {len(LANGS)} languages × {len(KEYS)} strings + {len(PLURAL_KEYS)} counted strings to Resources/Localizations")
