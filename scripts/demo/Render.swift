import AppKit

// MARK: - Timeline (seconds)

enum T {
    static let clickMenu1 = 2.4, clickTidyButton = 3.5, clickTidy = 5.3
    static let flyStart = 5.4, flyEnd = 6.7
    static let clickMenu2 = 8.3, clickDupes = 9.3, clickTrash = 10.9
    static let endFadeStart = 12.8, endFadeEnd = 13.2, total = 15.6
}

// MARK: - Layout

let menuBarH: CGFloat = 30
let cellW: CGFloat = 96, cellH: CGFloat = 98, iconSide: CGFloat = 58
let rows = 7

func slotOrigin(_ i: Int) -> CGPoint {
    let col = i / rows, row = i % rows
    return CGPoint(x: W - 16 - CGFloat(col + 1) * cellW, y: menuBarH + 8 + CGFloat(row) * cellH)
}

func iconRect(_ origin: CGPoint, scale: CGFloat = 1) -> CGRect {
    let side = iconSide * scale
    return CGRect(x: origin.x + (cellW - side) / 2, y: origin.y + 4 + (iconSide - side) / 2, width: side, height: side)
}

// Cursor targets inside each panel (points, from the panel's top-left).
let panelTargets: [PanelKind: CGPoint] = [
    .main1: CGPoint(x: 190, y: 70),     // Clean up Desktop
    .preview: CGPoint(x: 301, y: 456),  // Tidy N items
    .main2: CGPoint(x: 190, y: 143),    // Find duplicates
    .dupes: CGPoint(x: 294, y: 310),    // Move N to Trash
    .main3: CGPoint(x: 150, y: 215),    // rest the cursor below, so "Freed …" stays readable
]

// MARK: - Math

func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
func easeInOut(_ t: Double) -> Double { t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2 }
func lerp(_ a: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint {
    CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
}
func progress(_ t: Double, _ start: Double, _ end: Double) -> Double { clamp((t - start) / (end - start)) }

// MARK: - Text

func drawText(_ text: String, in rect: CGRect, size: CGFloat, weight: NSFont.Weight = .regular,
              color: NSColor = .white, align: NSTextAlignment = .center, shadow: Bool = false, lines: Int = 0,
              condensed: Bool = false) {
    let para = NSMutableParagraphStyle()
    para.alignment = align
    para.lineBreakMode = lines == 0 ? .byWordWrapping : .byTruncatingMiddle
    var attrs: [NSAttributedString.Key: Any] = [
        .font: condensed ? NSFont.systemFont(ofSize: size, weight: weight, width: .condensed)
                         : NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color, .paragraphStyle: para,
    ]
    if shadow {
        let s = NSShadow()
        s.shadowColor = NSColor.black.withAlphaComponent(0.8)
        s.shadowBlurRadius = condensed ? 10 : 3
        s.shadowOffset = NSSize(width: 0, height: -1)
        attrs[.shadow] = s
    }
    (text as NSString).draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: attrs)
}

func textWidth(_ text: String, size: CGFloat, weight: NSFont.Weight = .regular) -> CGFloat {
    (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: weight)]).width
}

func symbol(_ name: String, _ size: CGFloat) -> NSImage {
    let config = NSImage.SymbolConfiguration(pointSize: size, weight: .medium)
        .applying(.init(paletteColors: [.white]))
    return NSImage(systemSymbolName: name, accessibilityDescription: nil)!.withSymbolConfiguration(config)!
}

func draw(_ image: NSImage, in rect: CGRect, alpha: CGFloat = 1) {
    image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: alpha, respectFlipped: true, hints: nil)
}

// MARK: - Canvas

/// A bitmap in points (scale 2), origin top-left.
func withCanvas(width: CGFloat, height: CGFloat, _ body: () -> Void) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(width * 2), pixelsHigh: Int(height * 2),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: width, height: height)
    let base = NSGraphicsContext(bitmapImageRep: rep)!
    let cg = base.cgContext
    cg.translateBy(x: 0, y: height)
    cg.scaleBy(x: 1, y: -1)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
    body()
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func wallpaper() -> NSImage {
    let rep = withCanvas(width: W, height: H) {
        let cg = NSGraphicsContext.current!.cgContext
        let space = CGColorSpaceCreateDeviceRGB()
        let base = CGGradient(colorsSpace: space, colors: [
            NSColor(red: 0.08, green: 0.10, blue: 0.27, alpha: 1).cgColor,
            NSColor(red: 0.33, green: 0.15, blue: 0.50, alpha: 1).cgColor,
        ] as CFArray, locations: [0, 1])!
        cg.drawLinearGradient(base, start: .zero, end: CGPoint(x: W, y: H), options: [])
        for (center, radius, color) in [
            (CGPoint(x: 1020, y: 660), 460.0, NSColor(red: 1.0, green: 0.45, blue: 0.35, alpha: 0.55)),
            (CGPoint(x: 230, y: 180), 420.0, NSColor(red: 0.20, green: 0.60, blue: 1.0, alpha: 0.45)),
            (CGPoint(x: 680, y: 430), 330.0, NSColor(red: 0.75, green: 0.30, blue: 1.0, alpha: 0.40)),
        ] {
            let g = CGGradient(colorsSpace: space, colors: [color.cgColor, color.withAlphaComponent(0).cgColor] as CFArray,
                               locations: [0, 1])!
            cg.drawRadialGradient(g, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: [])
        }
    }
    let image = NSImage(size: NSSize(width: W, height: H))
    image.addRepresentation(rep)
    return image
}

// MARK: - Scene

@MainActor
func renderVideo(built: Built, home: URL) {
    let wall = wallpaper()
    let cursor = NSCursor.arrow.image
    let hot = NSCursor.arrow.hotSpot
    let english = !ru

    // Menu bar layout (right side): [✨] [wifi] [battery] [clock]
    let clock = ru ? "Ср, 2 дек.  10:41" : "Wed 2 Dec  10:41"
    let clockW = textWidth(clock, size: 13.5, weight: .medium)
    let clockX = W - 14 - clockW
    let batteryRect = CGRect(x: clockX - 14 - 27, y: 8, width: 27, height: 13)
    let wifiRect = CGRect(x: batteryRect.minX - 14 - 18, y: 8, width: 18, height: 14)
    let sparkleRect = CGRect(x: wifiRect.minX - 16 - 18, y: 6, width: 18, height: 18)
    let sparkleCenter = CGPoint(x: sparkleRect.midX, y: sparkleRect.midY)

    // In the vertical cut the menu hangs a bit further left, clear of TikTok's right-side buttons.
    let panelInset: CGFloat = mode == "gif" ? 10 : 130
    func panelOrigin(_ image: NSImage) -> CGPoint { CGPoint(x: W - panelInset - image.size.width, y: menuBarH + 6) }
    func target(_ kind: PanelKind) -> CGPoint {
        let o = panelOrigin(built.panels[kind]!)
        return CGPoint(x: o.x + panelTargets[kind]!.x, y: o.y + panelTargets[kind]!.y)
    }

    // The new folder lands in the first slot not taken by a folder that stays (e.g. "Projects").
    let tidiedSlot = built.before.firstIndex { !$0.isFolder } ?? built.before.count
    let start = CGPoint(x: 900, y: 600)
    // Cursor path: (time, position). Linear segments, eased.
    let path: [(Double, CGPoint)] = [
        (0, start), (1.5, CGPoint(x: 940, y: 560)),
        (2.3, sparkleCenter), (T.clickMenu1 + 0.25, sparkleCenter),
        (3.35, target(.main1)), (T.clickTidyButton + 0.2, target(.main1)),
        (4.6, target(.preview)), (T.clickTidy + 0.1, target(.preview)),
        (6.4, CGPoint(x: 980, y: 520)), (7.5, CGPoint(x: 990, y: 500)),
        (8.2, sparkleCenter), (T.clickMenu2 + 0.2, sparkleCenter),
        (9.15, target(.main2)), (T.clickDupes + 0.2, target(.main2)),
        (10.4, target(.dupes)), (T.clickTrash + 0.2, target(.dupes)),
        (11.8, target(.main3)), (T.total, target(.main3)),
    ]
    func cursorPos(_ t: Double) -> CGPoint {
        for i in 1..<path.count where t <= path[i].0 {
            let (t0, p0) = path[i - 1], (t1, p1) = path[i]
            return lerp(p0, p1, easeInOut(progress(t, t0, t1)))
        }
        return path.last!.1
    }
    let clicks = [T.clickMenu1, T.clickTidyButton, T.clickTidy, T.clickMenu2, T.clickDupes, T.clickTrash]

    func openPanel(_ t: Double) -> (PanelKind, CGFloat)? {
        let fadeIn = { (t0: Double) in CGFloat(progress(t, t0, t0 + 0.12)) }
        switch t {
        case T.clickMenu1..<T.clickTidyButton: return (.main1, fadeIn(T.clickMenu1))
        case T.clickTidyButton..<T.clickTidy: return (.preview, 1)
        case T.clickMenu2..<T.clickDupes: return (.main2, fadeIn(T.clickMenu2))
        case T.clickDupes..<T.clickTrash: return (.dupes, 1)
        case T.clickTrash..<T.endFadeEnd: return (.main3, 1)
        default: return nil
        }
    }

    let captionsEN: [(Double, String)] = [
        (0, "Messy Desktop?"), (T.clickMenu1, "One click in Broom…"),
        (T.clickTidy, "…everything sorted into one folder"), (T.clickMenu2, "It finds duplicates too"),
        (T.clickTrash, "Freed \(built.freed) 🎉"),
    ]
    let captionsRU: [(Double, String)] = [
        (0, "Твой рабочий стол\nтак выглядит? 😩"), (T.clickMenu1, "Одна кнопка\nв Broom…"),
        (T.clickTidy, "…и всё разложено\nпо папкам ✨"), (T.clickMenu2, "А ещё он находит\nдубликаты"),
        (T.clickTrash, "Минус \(built.freed)\nмусора 🗑️"),
    ]
    func caption(_ t: Double) -> String { (english ? captionsEN : captionsRU).last { t >= $0.0 }!.1 }

    // One horizontal frame of the desktop scene.
    func scene(_ t: Double, gifCaption: Bool) -> NSBitmapImageRep {
        withCanvas(width: W, height: H) {
            draw(wall, in: CGRect(x: 0, y: 0, width: W, height: H))

            // Desktop icons
            let flying = t >= T.flyStart
            let tidiedOrigin = slotOrigin(tidiedSlot)
            var fileIndex = 0
            for (i, item) in built.before.enumerated() {
                let origin = slotOrigin(i)
                if item.isFolder {
                    draw(item.icon, in: iconRect(origin))
                    drawText(item.name, in: CGRect(x: origin.x + 2, y: origin.y + iconSide + 8, width: cellW - 4, height: 30),
                             size: 11.5, weight: .medium, shadow: true, lines: 2)
                    continue
                }
                let p = flying ? easeInOut(progress(t, T.flyStart + Double(fileIndex) * 0.028, T.flyStart + Double(fileIndex) * 0.028 + 0.5)) : 0
                fileIndex += 1
                if p >= 1 { continue }
                let pos = lerp(origin, tidiedOrigin, p)
                let alpha = CGFloat(1 - max(0, (p - 0.65) / 0.35))
                draw(item.icon, in: iconRect(pos, scale: CGFloat(1 - 0.55 * p)), alpha: alpha)
                if p == 0 {
                    drawText(item.name, in: CGRect(x: origin.x + 2, y: origin.y + iconSide + 8, width: cellW - 4, height: 30),
                             size: 11.5, weight: .medium, shadow: true, lines: 2)
                }
            }
            if flying {
                let pop = progress(t, T.flyStart, T.flyStart + 0.25)
                let settle = progress(t, T.flyEnd - 0.1, T.flyEnd + 0.15)
                let scale = CGFloat(pop * (1.12 - 0.12 * settle))
                if scale > 0 {
                    draw(built.tidiedIcon, in: iconRect(tidiedOrigin, scale: scale))
                    drawText(Organizer.tidyFolderName,
                             in: CGRect(x: tidiedOrigin.x + 2, y: tidiedOrigin.y + iconSide + 8, width: cellW - 4, height: 30),
                             size: 11.5, weight: .medium, shadow: true, lines: 2)
                }
            }

            // Menu bar
            NSColor.black.withAlphaComponent(0.28).setFill()
            CGRect(x: 0, y: 0, width: W, height: menuBarH).fill()
            draw(symbol("apple.logo", 15), in: CGRect(x: 18, y: 6, width: 15, height: 18))
            var x: CGFloat = 50
            let items = ru ? ["Finder", "Файл", "Правка", "Вид", "Переход", "Окно", "Справка"]
                           : ["Finder", "File", "Edit", "View", "Go", "Window", "Help"]
            for (i, item) in items.enumerated() {
                let weight: NSFont.Weight = i == 0 ? .bold : .medium
                drawText(item, in: CGRect(x: x, y: 6, width: 200, height: 20), size: 13.5, weight: weight, align: .left)
                x += textWidth(item, size: 13.5, weight: weight) + 20
            }
            drawText(clock, in: CGRect(x: clockX, y: 6, width: clockW + 4, height: 20), size: 13.5, weight: .medium, align: .left)
            draw(symbol("battery.75percent", 13), in: batteryRect)
            draw(symbol("wifi", 13), in: wifiRect)
            if openPanel(t) != nil {
                NSColor.white.withAlphaComponent(0.22).setFill()
                NSBezierPath(roundedRect: sparkleRect.insetBy(dx: -6, dy: -2), xRadius: 6, yRadius: 6).fill()
            }
            draw(symbol("sparkles", 15), in: sparkleRect)

            // Broom's menu
            if let (kind, alpha) = openPanel(t) {
                let image = built.panels[kind]!
                let o = panelOrigin(image)
                NSGraphicsContext.saveGraphicsState()
                let s = NSShadow()
                s.shadowColor = NSColor.black.withAlphaComponent(0.55 * alpha)
                s.shadowBlurRadius = 28
                s.shadowOffset = NSSize(width: 0, height: -10)
                s.set()
                draw(image, in: CGRect(origin: o, size: image.size), alpha: alpha)
                NSGraphicsContext.restoreGraphicsState()
            }

            // Cursor + click ripple
            let c = cursorPos(t)
            for click in clicks where t >= click && t < click + 0.35 {
                let k = progress(t, click, click + 0.35)
                let r = CGFloat(6 + 20 * k)
                NSColor.white.withAlphaComponent(CGFloat(0.55 * (1 - k))).setFill()
                NSBezierPath(ovalIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)).fill()
            }
            let pressed = clicks.contains { t >= $0 && t < $0 + 0.12 }
            let cs: CGFloat = pressed ? 1.05 : 1.25
            draw(cursor, in: CGRect(x: c.x - hot.x * cs, y: c.y - hot.y * cs,
                                    width: cursor.size.width * cs, height: cursor.size.height * cs))

            if gifCaption {
                let text = caption(t)
                let w = textWidth(text, size: 22, weight: .semibold) + 44
                let rect = CGRect(x: (W - w) / 2, y: H - 74, width: w, height: 46)
                NSColor.black.withAlphaComponent(0.62).setFill()
                NSBezierPath(roundedRect: rect, xRadius: 23, yRadius: 23).fill()
                drawText(text, in: rect.insetBy(dx: 0, dy: 10), size: 22, weight: .semibold)
            }
        }
    }

    func endCard(width: CGFloat, height: CGFloat, vertical: Bool) -> NSBitmapImageRep {
        withCanvas(width: width, height: height) {
            let cg = NSGraphicsContext.current!.cgContext
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
                NSColor(red: 0.07, green: 0.07, blue: 0.13, alpha: 1).cgColor,
                NSColor(red: 0.22, green: 0.11, blue: 0.36, alpha: 1).cgColor,
            ] as CFArray, locations: [0, 1])!
            cg.drawLinearGradient(g, start: .zero, end: CGPoint(x: width, y: height), options: [])
            let mid = height / 2
            let lines: [(String, CGFloat, NSFont.Weight, NSColor, CGFloat)] = english ? [
                ("🧹 Broom", 76, .heavy, .white, -150),
                ("Clean up your Mac in one click", 30, .semibold, .white, -40),
                ("Free · Open source · Runs on your Mac", 22, .medium, .white.withAlphaComponent(0.7), 10),
                ("github.com/Amirkapasov/broom", 24, .semibold, NSColor(red: 0.6, green: 0.8, blue: 1, alpha: 1), 90),
            ] : [
                ("🧹 Broom", 64, .heavy, .white, -190),
                ("Убирает Mac\nв одну кнопку", 34, .bold, .white, -80),
                ("Бесплатно · Open source", 22, .medium, .white.withAlphaComponent(0.7), 40),
                ("Ссылка в профиле ⭐", 28, .bold, NSColor(red: 1, green: 0.85, blue: 0.4, alpha: 1), 120),
                ("github.com/Amirkapasov/broom", 18, .semibold, NSColor(red: 0.6, green: 0.8, blue: 1, alpha: 1), 175),
            ]
            for (text, size, weight, color, dy) in lines {
                drawText(text, in: CGRect(x: 20, y: mid + dy, width: width - 40, height: size * 2.6),
                         size: size, weight: weight, color: color)
            }
        }
    }

    // Editorial cut (style from the talking-head-edit-style skill) lives in Editorial.swift.
    if mode == "editorial" || mode == "storyboard" {
        renderEditorial(built: built, scene: { scene($0, gifCaption: false) }, storyboardOnly: mode == "storyboard")
        return
    }

    let framesDir = outDir.appendingPathComponent("frames", isDirectory: true)
    try? FileManager.default.removeItem(at: framesDir)
    try! FileManager.default.createDirectory(at: framesDir, withIntermediateDirectories: true)

    // Both cuts use the same camera / hits / captions; they differ only in frame shape and layout.
    let vertical = mode == "vertical"
    let VW: CGFloat = vertical ? 540 : W, VH: CGFloat = vertical ? 960 : H
    let aspect = VH / VW
    let endH = vertical ? endCard(width: VW, height: VH, vertical: true) : endCard(width: W, height: H, vertical: false)
    let endImage = NSImage(size: endH.size); endImage.addRepresentation(endH)

    // MARK: Camera cut (TikTok / Reels vertical, README GIF horizontal)
    // One accent colour, a camera that never stops moving, punch-ins on clicks,
    // and two hits: the folder landing and the freed-space number.
    let accent = NSColor(red: 1, green: 0.84, blue: 0.24, alpha: 1)
    let landing = T.flyEnd - 0.1
    let numberIn = T.clickTrash + 0.2
    let numberHit = numberIn + 0.6
    let freedValue = Double(built.freed.split(separator: " ").first.map { $0.replacingOccurrences(of: ",", with: ".") } ?? "0") ?? 0
    let freedUnit = ru ? "МБ" : "MB"
    func formatFreed(_ v: Double) -> String {
        let s = String(format: "%.1f", v)
        return "−" + (ru ? s.replacingOccurrences(of: ".", with: ",") : s) + " " + freedUnit
    }

    struct Cam { let t: Double; let x: CGFloat; let y: CGFloat; let w: CGFloat }
    let cams: [Cam] = vertical ? [
        Cam(t: 0, x: 1060, y: 400, w: 450), Cam(t: 2.25, x: 1060, y: 400, w: 418),      // slow push on the mess
        Cam(t: 2.7, x: 965, y: 365, w: 420), Cam(t: 3.45, x: 965, y: 365, w: 410),      // punch-in: menu opens
        Cam(t: 3.8, x: 990, y: 400, w: 450), Cam(t: 5.25, x: 990, y: 400, w: 440),      // preview (keep Tidy clear of TikTok's buttons)
        Cam(t: 5.7, x: 1110, y: 320, w: 380), Cam(t: landing, x: 1130, y: 300, w: 345),  // follow icons into the folder
        Cam(t: 7.7, x: 1080, y: 390, w: 440), Cam(t: 8.25, x: 1070, y: 390, w: 450),     // breathe out: clean desktop
        Cam(t: 8.7, x: 965, y: 365, w: 420), Cam(t: 9.3, x: 965, y: 365, w: 410),        // menu again
        Cam(t: 9.7, x: 990, y: 400, w: 450), Cam(t: T.total, x: 990, y: 400, w: 440),    // duplicates
    ] : [
        Cam(t: 0, x: 640, y: 400, w: 1280), Cam(t: 2.25, x: 760, y: 380, w: 1150),       // slow push on the mess
        Cam(t: 2.7, x: 830, y: 282, w: 900), Cam(t: 3.45, x: 830, y: 276, w: 880),       // punch-in: menu opens
        Cam(t: 3.8, x: 780, y: 313, w: 1000), Cam(t: 5.25, x: 790, y: 313, w: 980),      // preview
        Cam(t: 5.7, x: 980, y: 260, w: 860), Cam(t: landing, x: 1000, y: 250, w: 780),   // follow icons into the folder
        Cam(t: 7.7, x: 640, y: 400, w: 1280), Cam(t: 8.25, x: 660, y: 390, w: 1240),     // breathe out: clean desktop
        Cam(t: 8.7, x: 830, y: 282, w: 900), Cam(t: 9.3, x: 830, y: 276, w: 880),        // menu again
        Cam(t: 9.7, x: 805, y: 300, w: 950), Cam(t: T.total, x: 810, y: 300, w: 930),    // duplicates
    ]
    func camera(_ t: Double) -> CGRect {
        var a = cams.last!, b = cams.last!
        for i in 1..<cams.count where t <= cams[i].t { a = cams[i - 1]; b = cams[i]; break }
        let k = CGFloat(a.t == b.t ? 0 : easeInOut(progress(t, a.t, b.t)))
        let w = a.w + (b.w - a.w) * k
        var x = a.x + (b.x - a.x) * k, y = a.y + (b.y - a.y) * k
        let h = w * aspect
        if t >= landing && t < landing + 0.25 {                    // camera shake on the hit
            let d = CGFloat(1 - progress(t, landing, landing + 0.25))
            x += CGFloat(sin(t * 95)) * 5 * d
            y += CGFloat(cos(t * 80)) * 4 * d
        }
        x = min(max(x, w / 2), W - w / 2)
        y = min(max(y, h / 2), H - h / 2)
        return CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h)
    }

    // (start, end, small line, BIG line).
    let vCaptions: [(Double, Double, String, String)] = ru ? [
        (-0.2, T.clickMenu1, "это твой рабочий стол? 😩", "28 ФАЙЛОВ"),
        (T.clickMenu1, T.clickTidyButton, "одна кнопка в", "BROOM 🧹"),
        (landing, T.clickMenu2, "всё разложено по категориям", "1 ПАПКА ✨"),
        (T.clickMenu2, T.clickTrash, "а ещё он находит", "ДУБЛИКАТЫ"),
    ] : [
        (-0.2, T.clickMenu1, "is this your Desktop? 😩", "28 FILES"),
        (T.clickMenu1, T.clickTidyButton, "one click in", "BROOM 🧹"),
        (landing, T.clickMenu2, "sorted into one folder", "1 FOLDER ✨"),
        (T.clickMenu2, T.clickTrash, "it also finds", "DUPLICATES"),
    ]

    // Caption block: vertical keeps it between 13% and 75% of the height (TikTok's UI covers the rest);
    // horizontal puts it low and centred.
    struct CaptionLayout { let plate: CGRect; let smallY: CGFloat; let bigY: CGFloat; let small: CGFloat; let big: CGFloat }
    let layout = vertical
        ? CaptionLayout(plate: CGRect(x: 22, y: 586, width: VW * 0.92 - 44, height: 126), smallY: 592, bigY: 622, small: 23, big: 66)
        : CaptionLayout(plate: CGRect(x: (W - 560) / 2, y: 616, width: 560, height: 140), smallY: 624, bigY: 656, small: 26, big: 74)

    /// Draws `body` scaled around `center` (for pop-in animations).
    func scaled(_ s: CGFloat, around center: CGPoint, _ body: () -> Void) {
        let cg = NSGraphicsContext.current!.cgContext
        cg.saveGState()
        cg.translateBy(x: center.x, y: center.y)
        cg.scaleBy(x: s, y: s)
        cg.translateBy(x: -center.x, y: -center.y)
        body()
        cg.restoreGState()
    }

    func flash(_ t: Double, at hit: Double, strength: CGFloat) {
        guard t >= hit && t < hit + 0.2 else { return }
        NSColor.white.withAlphaComponent(strength * CGFloat(1 - progress(t, hit, hit + 0.2))).setFill()
        CGRect(x: 0, y: 0, width: VW, height: VH).fill()
    }

    func cutFrame(_ t: Double, endAlpha: CGFloat) -> NSBitmapImageRep {
        let showNumber = t >= numberIn && endAlpha < 1
        let frame = (endAlpha >= 1 || showNumber) ? nil : scene(t, gifCaption: false)
        return withCanvas(width: VW, height: VH) {
            if let frame {
                let cam = camera(t)
                let crop = frame.cgImage!.cropping(to: CGRect(x: cam.minX * 2, y: cam.minY * 2,
                                                              width: cam.width * 2, height: cam.height * 2))!
                draw(NSImage(cgImage: crop, size: cam.size), in: CGRect(x: 0, y: 0, width: VW, height: VH))

                // Darken the lower part a little so captions always read.
                let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
                    NSColor.black.withAlphaComponent(0).cgColor, NSColor.black.withAlphaComponent(0.55).cgColor,
                ] as CFArray, locations: [0, 1])!
                NSGraphicsContext.current!.cgContext.drawLinearGradient(
                    g, start: CGPoint(x: 0, y: VH * 0.49), end: CGPoint(x: 0, y: VH), options: [.drawsAfterEndLocation])

                for (start, end, small, big) in vCaptions where t >= start && t < end {
                    let k = easeInOut(progress(t, start, start + 0.18))
                    let plate = layout.plate
                    scaled(1 + 0.3 * CGFloat(1 - k), around: CGPoint(x: plate.midX, y: plate.midY)) {
                        // Plate under the caption: a busy background needs a calm text block.
                        NSColor.black.withAlphaComponent(0.72 * CGFloat(k)).setFill()
                        NSBezierPath(roundedRect: plate, xRadius: 20, yRadius: 20).fill()
                        drawText(small, in: CGRect(x: plate.minX + 8, y: layout.smallY, width: plate.width - 16, height: layout.small * 1.6),
                                 size: layout.small, weight: .semibold, color: .white.withAlphaComponent(CGFloat(k)), shadow: true)
                        drawText(big, in: CGRect(x: plate.minX, y: layout.bigY, width: plate.width, height: layout.big * 1.4),
                                 size: layout.big, weight: .black, color: accent.withAlphaComponent(CGFloat(k)),
                                 shadow: true, condensed: true)
                    }
                }
                flash(t, at: landing, strength: 0.35)
            }

            if showNumber {
                NSColor(red: 0.05, green: 0.05, blue: 0.07, alpha: 1).setFill()
                CGRect(x: 0, y: 0, width: VW, height: VH).fill()
                let count = easeInOut(progress(t, numberIn, numberHit))
                let pop = t >= numberHit ? 1 + 0.35 * CGFloat(1 - easeInOut(progress(t, numberHit, numberHit + 0.18))) : 1
                let shake = t >= numberHit && t < numberHit + 0.25
                    ? CGFloat(sin(t * 90)) * 6 * CGFloat(1 - progress(t, numberHit, numberHit + 0.25)) : 0
                // Vertical: centred in the left 92% (clear of TikTok's buttons). Horizontal: centred.
                let colW = vertical ? VW * 0.92 : VW
                let mid = vertical ? CGFloat(440) : VH / 2
                let numberSize: CGFloat = vertical ? 104 : 150
                drawText(ru ? "освобождено" : "freed up", in: CGRect(x: 20, y: mid - numberSize * 1.05, width: colW - 40, height: 44),
                         size: vertical ? 26 : 32, weight: .semibold, color: .white.withAlphaComponent(0.65))
                scaled(pop, around: CGPoint(x: colW / 2, y: mid)) {
                    drawText(formatFreed(freedValue * count),
                             in: CGRect(x: 10 + shake, y: mid - numberSize * 0.62, width: colW - 20, height: numberSize * 1.35),
                             size: numberSize, weight: .black, color: accent, condensed: true)
                }
                drawText(ru ? "дубликатов → в Корзину 🗑️" : "of duplicates → Trash 🗑️",
                         in: CGRect(x: 20, y: mid + numberSize * 0.77, width: colW - 40, height: 44),
                         size: vertical ? 24 : 30, weight: .semibold, color: .white)
                flash(t, at: numberIn, strength: 0.5)
                flash(t, at: numberHit, strength: 0.3)
            }
            if endAlpha > 0 { draw(endImage, in: CGRect(x: 0, y: 0, width: VW, height: VH), alpha: endAlpha) }
        }
    }

    // Times of each sound effect, for scripts/demo/sfx.sh
    if vertical {
        let sfx: [(String, Double)] = [T.clickMenu1, T.clickTidyButton, T.clickTidy, T.clickMenu2, T.clickDupes, T.clickTrash]
            .map { ("click", $0) } + [
            ("pop", 0.0), ("whoosh", T.flyStart), ("boom", landing), ("whoosh", numberIn - 0.1),
            ("tick", numberIn + 0.1), ("boom", numberHit), ("ding", T.endFadeStart + 0.1),
        ]
        let text = sfx.map { "\($0.0) \(String(format: "%.3f", $0.1))" }.joined(separator: "\n") + "\n"
        try! text.write(to: outDir.appendingPathComponent("sfx.txt"), atomically: true, encoding: .utf8)
    }

    let total = Int(T.total * fps)
    for f in 0..<total {
        let t = Double(f) / fps
        let endAlpha = CGFloat(progress(t, T.endFadeStart, T.endFadeEnd))
        let rep = cutFrame(t, endAlpha: endAlpha)
        savePNG(rep, framesDir.appendingPathComponent(String(format: "%04d.png", f)))
        if f % 60 == 0 { print("frame \(f)/\(total)") }
    }
    print("done: \(total) frames in \(framesDir.path)")
}
