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
              color: NSColor = .white, align: NSTextAlignment = .center, shadow: Bool = false, lines: Int = 0) {
    let para = NSMutableParagraphStyle()
    para.alignment = align
    para.lineBreakMode = lines == 0 ? .byWordWrapping : .byTruncatingMiddle
    var attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color, .paragraphStyle: para,
    ]
    if shadow {
        let s = NSShadow()
        s.shadowColor = NSColor.black.withAlphaComponent(0.8)
        s.shadowBlurRadius = 3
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

    func panelOrigin(_ image: NSImage) -> CGPoint { CGPoint(x: W - 10 - image.size.width, y: menuBarH + 6) }
    func target(_ kind: PanelKind) -> CGPoint {
        let o = panelOrigin(built.panels[kind]!)
        return CGPoint(x: o.x + panelTargets[kind]!.x, y: o.y + panelTargets[kind]!.y)
    }

    // The new folder lands in the first slot not taken by a folder that stays (e.g. "Projects").
    let tidiedSlot = built.before.firstIndex { !$0.isFolder } ?? built.before.count
    let start = CGPoint(x: 560, y: 470)
    // Cursor path: (time, position). Linear segments, eased.
    let path: [(Double, CGPoint)] = [
        (0, start), (1.5, CGPoint(x: 600, y: 440)),
        (2.3, sparkleCenter), (T.clickMenu1 + 0.25, sparkleCenter),
        (3.35, target(.main1)), (T.clickTidyButton + 0.2, target(.main1)),
        (4.6, target(.preview)), (T.clickTidy + 0.1, target(.preview)),
        (6.4, CGPoint(x: 760, y: 420)), (7.5, CGPoint(x: 770, y: 400)),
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

    let framesDir = outDir.appendingPathComponent("frames", isDirectory: true)
    try? FileManager.default.removeItem(at: framesDir)
    try! FileManager.default.createDirectory(at: framesDir, withIntermediateDirectories: true)

    let vertical = mode == "vertical"
    let VW: CGFloat = 540, VH: CGFloat = 960
    let endH = vertical ? endCard(width: VW, height: VH, vertical: true) : endCard(width: W, height: H, vertical: false)
    let endImage = NSImage(size: endH.size); endImage.addRepresentation(endH)

    let total = Int(T.total * fps)
    for f in 0..<total {
        let t = Double(f) / fps
        let endAlpha = CGFloat(progress(t, T.endFadeStart, T.endFadeEnd))
        let rep: NSBitmapImageRep
        if !vertical {
            let frame = endAlpha >= 1 ? nil : scene(t, gifCaption: true)
            rep = withCanvas(width: W, height: H) {
                if let frame { draw(NSImage(cgImage: frame.cgImage!, size: NSSize(width: W, height: H)), in: CGRect(x: 0, y: 0, width: W, height: H)) }
                if endAlpha > 0 { draw(endImage, in: CGRect(x: 0, y: 0, width: W, height: H), alpha: endAlpha) }
            }
        } else {
            let frame = endAlpha >= 1 ? nil : scene(t, gifCaption: false)
            rep = withCanvas(width: VW, height: VH) {
                NSColor(red: 0.06, green: 0.06, blue: 0.09, alpha: 1).setFill()
                CGRect(x: 0, y: 0, width: VW, height: VH).fill()
                if let frame {
                    // Zoom into the top-right corner of the screen, where the menu and icons are,
                    // so Broom's UI is readable on a phone.
                    let cropX: CGFloat = 830, cropW = W - cropX, cropH: CGFloat = 600
                    let crop = frame.cgImage!.cropping(to: CGRect(x: cropX * 2, y: 0, width: cropW * 2, height: cropH * 2))!
                    let sceneH = cropH * VW / cropW
                    draw(NSImage(cgImage: crop, size: NSSize(width: cropW, height: cropH)),
                         in: CGRect(x: 0, y: 200, width: VW, height: sceneH))
                    drawText(caption(t), in: CGRect(x: 20, y: 85, width: VW - 40, height: 110), size: 34, weight: .heavy)
                    drawText("🧹 Broom · github.com/Amirkapasov/broom",
                             in: CGRect(x: 20, y: 200 + sceneH + 8, width: VW - 40, height: 24),
                             size: 13, weight: .semibold, color: .white.withAlphaComponent(0.6))
                }
                if endAlpha > 0 { draw(endImage, in: CGRect(x: 0, y: 0, width: VW, height: VH), alpha: endAlpha) }
            }
        }
        savePNG(rep, framesDir.appendingPathComponent(String(format: "%04d.png", f)))
        if f % 60 == 0 { print("frame \(f)/\(total)") }
    }
    print("done: \(total) frames in \(framesDir.path)")
}
