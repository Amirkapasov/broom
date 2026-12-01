import AppKit
import CoreImage

// Editorial cut, following the "talking-head-edit-style" skill (Reels by Sergienko):
// near-white paper (#FBFAF7) with a 60 px grid, Helvetica Neue (bold grotesque for captions,
// condensed black for headings), one accent colour (#FF6B1A), no zoom and straight cuts,
// easeInOutCubic for moves, easeOutQuint for appearances, a sound effect on every movement.
// Broom has no talking head, so the skill's footage scenes are filled with the app on a fake Desktop.

private let paperColor = NSColor(srgbRed: 0xFB / 255, green: 0xFA / 255, blue: 0xF7 / 255, alpha: 1)
private let ink = NSColor(srgbRed: 0.07, green: 0.07, blue: 0.08, alpha: 1)
private let orange = NSColor(srgbRed: 1, green: 0x6B / 255, blue: 0x1A / 255, alpha: 1)
private let grayInk = NSColor(srgbRed: 0.47, green: 0.47, blue: 0.49, alpha: 1)

private func easeInOutCubic(_ t: Double) -> Double { t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2 }
private func easeOutQuint(_ t: Double) -> Double { 1 - pow(1 - t, 5) }

private func helvetica(_ style: String, _ size: CGFloat) -> NSFont {
    NSFont(name: "HelveticaNeue\(style.isEmpty ? "" : "-" + style)", size: size) ?? .systemFont(ofSize: size, weight: .bold)
}

private func attributed(_ s: String, _ font: NSFont, _ color: NSColor, kern: CGFloat = 0, shadow: NSShadow? = nil) -> NSAttributedString {
    var attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color, .kern: kern]
    if let shadow { attrs[.shadow] = shadow }
    return NSAttributedString(string: s, attributes: attrs)
}

/// Draws a single line. `anchor` x: 0 = left, 0.5 = centre. y is the top of the line box.
private func line(_ s: NSAttributedString, x: CGFloat, y: CGFloat, anchor: CGFloat = 0) {
    let size = s.size()
    s.draw(at: CGPoint(x: x - size.width * anchor, y: y))
}

/// Fade + small rise, easeOutQuint — the skill's "appearance".
private func appear(_ t: Double, at start: Double, duration: Double = 1.1) -> (alpha: CGFloat, dy: CGFloat) {
    let k = easeOutQuint(progress(t, start, start + duration))
    return (CGFloat(k), CGFloat(1 - k) * 14)
}

private func ruFiles(_ n: Int) -> String {
    let m10 = n % 10, m100 = n % 100
    if m10 == 1 && m100 != 11 { return "\(n) файл" }
    if (2...4).contains(m10) && !(12...14).contains(m100) { return "\(n) файла" }
    return "\(n) файлов"
}

@MainActor
func renderEditorial(built: Built, scene: (Double) -> NSBitmapImageRep, storyboardOnly: Bool) {
    let VW: CGFloat = 540, VH: CGFloat = 960       // 1080×1920 at 2x
    let grid: CGFloat = 30                           // 60 px
    let panelH: CGFloat = 13 * grid + 40             // 430 pt, text panel of the split screen
    let freedText = built.freed.lowercased().replacingOccurrences(of: "mb", with: "мб")

    // Timeline (seconds), paced so each scene can be read: big moves 1–1.5 s, small ones ~1 s with a
    // 0.15–0.2 s stagger, and a short hold after every scene settles.
    let s1 = 0.0, slide1 = 1.0, s2 = 4.0, s3 = 10.5, s4 = 14.5, slide4 = 14.5, s5 = 19.0, end = 22.0

    // The app footage runs on the demo's own clock (Render.swift's T). Each piece maps an edit time range
    // onto a demo time range, which slows the UI down (~0.7×) without changing what happens in it.
    let remap: [(e0: Double, e1: Double, d0: Double, d1: Double)] = [
        (s1, s2, 0.0, 1.4),          // cursor drifts over the mess
        (s2, 5.6, 2.25, 3.45),       // menu opens, cursor goes to "Clean up Desktop"
        (5.6, 8.4, 3.45, 5.35),      // preview, then "Tidy"
        (8.4, s3, 5.35, 6.9),        // icons fly into the folder
        (s4, 17.6, 9.35, T.clickTrash), // duplicates, "Move to Trash"
        (17.6, s5, T.clickTrash, 11.6),
    ]
    func demoTime(_ t: Double) -> Double {
        guard let r = remap.first(where: { t >= $0.e0 && t < $0.e1 }) ?? remap.last(where: { t >= $0.e1 }) else { return 0 }
        return r.d0 + (r.d1 - r.d0) * progress(t, r.e0, r.e1)
    }
    /// Edit time at which a demo-clock event (e.g. a click) shows up on screen.
    func editTime(_ d: Double) -> Double {
        let r = remap.first { d >= $0.d0 && d <= $0.d1 }!
        return r.e0 + (r.e1 - r.e0) * (d - r.d0) / (r.d1 - r.d0)
    }

    struct Cam { let x: CGFloat; let y: CGFloat; let w: CGFloat }
    func rect(_ c: Cam) -> CGRect {
        let h = c.w * VH / VW
        let x = min(max(c.x, c.w / 2), W - c.w / 2), y = min(max(c.y, h / 2), H - h / 2)
        return CGRect(x: x - c.w / 2, y: y - h / 2, width: c.w, height: h)
    }
    // Fixed shots: the skill says no zoom, only straight cuts between framings.
    let messShot = Cam(x: 1060, y: 400, w: 450)
    let menuShot = Cam(x: 965, y: 365, w: 420)
    let previewShot = Cam(x: 990, y: 400, w: 450)
    let folderShot = Cam(x: 1120, y: 300, w: 360)
    let dupesShot = Cam(x: 990, y: 400, w: 450)

    func shot(_ t: Double) -> Cam {
        switch t {
        case ..<s2: return messShot
        case ..<5.6: return menuShot
        case ..<8.4: return previewShot
        case ..<s3: return folderShot
        default: return dupesShot
        }
    }

    func footage(_ t: Double, in dest: CGRect) {
        let frame = scene(demoTime(t))
        let cam = rect(shot(t))
        let crop = frame.cgImage!.cropping(to: CGRect(x: cam.minX * 2, y: cam.minY * 2, width: cam.width * 2, height: cam.height * 2))!
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: dest).addClip()
        // Full-height footage, pushed down by the panel (no scaling = no zoom).
        draw(NSImage(cgImage: crop, size: cam.size), in: CGRect(x: 0, y: dest.minY, width: VW, height: VH))
        NSGraphicsContext.restoreGraphicsState()
    }

    func paper(_ r: CGRect) {
        paperColor.setFill()
        r.fill()
        NSColor.black.withAlphaComponent(0.06).setStroke()
        let path = NSBezierPath()
        path.lineWidth = 0.5
        var x = r.minX; while x <= r.maxX { path.move(to: CGPoint(x: x, y: r.minY)); path.line(to: CGPoint(x: x, y: r.maxY)); x += grid }
        var y = r.minY; while y <= r.maxY { path.move(to: CGPoint(x: r.minX, y: y)); path.line(to: CGPoint(x: r.maxX, y: y)); y += grid }
        path.stroke()
    }

    // Captions: bold grotesque, white, lowercase, 1–2 words, no animation, back to back.
    // The skill asks for a barely-there shadow (blur 3, 16%), which works over a face on a calm background.
    // Over a busy Desktop that is unreadable, so captions sit low over a soft dark gradient with a stronger shadow.
    let captionShadow: NSShadow = {
        let s = NSShadow(); s.shadowBlurRadius = 6; s.shadowColor = NSColor.black.withAlphaComponent(0.45); return s
    }()
    let captions: [(Double, String)] = [
        (4.0, "одна кнопка"), (4.8, "в broom"), (5.6, "смотришь"), (6.4, "что куда"), (7.3, "уедет"),
        (8.4, "и всё"), (9.2, "в одной"), (9.8, "папке"),
    ]
    func caption(_ t: Double) {
        guard t >= s2 && t < s3, let current = captions.last(where: { t >= $0.0 }) else { return }
        let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [
            NSColor.black.withAlphaComponent(0).cgColor, NSColor.black.withAlphaComponent(0.6).cgColor,
        ] as CFArray, locations: [0, 1])!
        NSGraphicsContext.current!.cgContext.drawLinearGradient(
            g, start: CGPoint(x: 0, y: 620), end: CGPoint(x: 0, y: 860), options: [.drawsAfterEndLocation])
        line(attributed(current.1, helvetica("Bold", 30), .white, kern: -1.5, shadow: captionShadow), x: VW / 2, y: 760, anchor: 0.5)
    }

    /// Two-line condensed heading: first line ink, second accent.
    func heading(_ first: String, _ second: String, y: CGFloat, t: Double, at start: Double) {
        let font = helvetica("CondensedBlack", 76)
        let a1 = appear(t, at: start), a2 = appear(t, at: start + 0.15)
        line(attributed(first, font, ink.withAlphaComponent(a1.alpha), kern: -1), x: grid, y: y + a1.dy)
        line(attributed(second, font, orange.withAlphaComponent(a2.alpha), kern: -1), x: grid, y: y + 70 + a2.dy)
    }
    func small(_ s: String, y: CGFloat, t: Double, at start: Double, color: NSColor = grayInk, size: CGFloat = 13) {
        let a = appear(t, at: start)
        line(attributed(s, helvetica("", size), color.withAlphaComponent(a.alpha)), x: grid, y: y + a.dy)
    }

    // Apple-style letters: out of blur, slight rise, one every 0.08 s.
    let ciContext = CIContext()
    func blurredLetter(_ s: String, font: NSFont, color: NSColor, blur: CGFloat) -> NSImage {
        let a = attributed(s, font, color)
        let pad: CGFloat = 30
        let size = CGSize(width: ceil(a.size().width) + pad * 2, height: ceil(a.size().height) + pad * 2)
        let img = NSImage(size: size, flipped: true) { _ in a.draw(at: CGPoint(x: pad, y: pad)); return true }
        guard blur > 0.2, let tiff = img.tiffRepresentation, let ci = CIImage(data: tiff) else { return img }
        let out = ci.clampedToExtent().applyingGaussianBlur(sigma: Double(blur) * 2).cropped(to: ci.extent)
        guard let cg = ciContext.createCGImage(out, from: ci.extent) else { return img }
        return NSImage(cgImage: cg, size: size)
    }

    func frame(_ t: Double) -> NSBitmapImageRep {
        withCanvas(width: VW, height: VH) {
            switch t {
            case ..<s2:
                // 1. Hook on the mess, then the split screen opens (~0.85 s).
                let k = CGFloat(easeInOutCubic(progress(t, slide1, slide1 + 0.85)))
                let ph = panelH * k
                footage(t, in: CGRect(x: 0, y: ph, width: VW, height: VH - ph))
                if ph > 0 {
                    paper(CGRect(x: 0, y: 0, width: VW, height: ph))
                    NSGraphicsContext.saveGraphicsState()
                    NSBezierPath(rect: CGRect(x: 0, y: 0, width: VW, height: ph)).addClip()
                    small("02.12.2026 · mac · рабочий стол", y: grid + 6, t: t, at: slide1 + 0.3)
                    heading("РАБОЧИЙ СТОЛ", "28 ФАЙЛОВ", y: grid * 2 + 20, t: t, at: slide1 + 0.45)
                    small("знакомо? давай уберём это одной кнопкой", y: grid * 11 + 6, t: t, at: slide1 + 0.75, color: ink, size: 16)
                    NSGraphicsContext.restoreGraphicsState()
                }

            case ..<s3:
                // 2. Broom at work: straight cuts, captions over footage.
                footage(t, in: CGRect(x: 0, y: 0, width: VW, height: VH))
                caption(t)

            case ..<s4:
                // 3. Object with infographic: folder rises, accent circle grows, 5 labels 72° apart.
                paper(CGRect(x: 0, y: 0, width: VW, height: VH))
                small("разобрано · \(ruFiles(built.tidyCount)) → 1 папка", y: grid + 6, t: t, at: s3 + 0.1)
                let center = CGPoint(x: VW / 2, y: 450)
                let circleK = CGFloat(easeOutQuint(progress(t, s3 + 1.1, s3 + 1.9)))
                if circleK > 0 {
                    orange.setFill()
                    let r = 92 * circleK
                    NSBezierPath(ovalIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)).fill()
                }
                let rise = CGFloat(easeOutQuint(progress(t, s3 + 0.1, s3 + 1.4)))
                let iconSide: CGFloat = 132
                let iconY = center.y - iconSide / 2 + (1 - rise) * 560
                draw(built.tidiedIcon, in: CGRect(x: center.x - iconSide / 2, y: iconY, width: iconSide, height: iconSide))
                for (i, item) in built.categories.prefix(5).enumerated() {
                    let angle = -Double.pi / 2 + Double(i) * 2 * Double.pi / 5
                    let p = CGPoint(x: center.x + CGFloat(cos(angle)) * 182, y: center.y + CGFloat(sin(angle)) * 182)
                    let a = appear(t, at: s3 + 1.9 + Double(i) * 0.2)
                    line(attributed(item.name.lowercased(), helvetica("Bold", 19), ink.withAlphaComponent(a.alpha)),
                         x: p.x, y: p.y - 22 + a.dy, anchor: 0.5)
                    line(attributed(ruFiles(item.count), helvetica("LightItalic", 15), grayInk.withAlphaComponent(a.alpha)),
                         x: p.x, y: p.y + 2 + a.dy, anchor: 0.5)
                }

            case ..<s5:
                // 4. Split screen with a numbered list; the app below finishes the job.
                let k = CGFloat(easeInOutCubic(progress(t, slide4, slide4 + 0.85)))
                let ph = panelH * k
                footage(t, in: CGRect(x: 0, y: ph, width: VW, height: VH - ph))
                if ph > 0 {
                    paper(CGRect(x: 0, y: 0, width: VW, height: ph))
                    NSGraphicsContext.saveGraphicsState()
                    NSBezierPath(rect: CGRect(x: 0, y: 0, width: VW, height: ph)).addClip()
                    small("дубликаты · рабочий стол + загрузки", y: grid + 6, t: t, at: slide4 + 0.3)
                    heading("НАШЁЛ", "ДУБЛИКАТЫ", y: grid * 2 + 20, t: t, at: slide4 + 0.45)
                    for (i, name) in built.duplicateNames.prefix(4).enumerated() {
                        let a = appear(t, at: slide4 + 1.3 + Double(i) * 0.2)
                        line(attributed("\(i + 1) .  \(name)", helvetica("", 17), ink.withAlphaComponent(a.alpha)),
                             x: grid, y: grid * 8 + 14 + CGFloat(i) * grid + a.dy)
                    }
                    small("−\(freedText) в корзину · вернуть можно одной кнопкой", y: grid * 12 + 22, t: t, at: slide4 + 2.3)
                    NSGraphicsContext.restoreGraphicsState()
                }

            default:
                // 5. Final phrase, letter by letter.
                paper(CGRect(x: 0, y: 0, width: VW, height: VH))
                let word = Array("BROOM")
                let font = helvetica("CondensedBlack", 150)
                let widths = word.map { attributed(String($0), font, ink).size().width }
                var x = (VW - widths.reduce(0, +)) / 2
                for (i, ch) in word.enumerated() {
                    let k = easeOutQuint(progress(t, s5 + 0.2 + Double(i) * 0.1, s5 + 0.2 + Double(i) * 0.1 + 0.8))
                    if k > 0 {
                        let img = blurredLetter(String(ch), font: font, color: ink, blur: CGFloat(1 - k) * 12)
                        draw(img, in: CGRect(x: x - 30, y: 330 - 30 + CGFloat(1 - k) * 18, width: img.size.width, height: img.size.height),
                             alpha: CGFloat(k))
                    }
                    x += widths[i]
                }
                let a = appear(t, at: s5 + 1.0)
                line(attributed("бесплатно · open source · для mac", helvetica("Bold", 22), orange.withAlphaComponent(a.alpha)),
                     x: VW / 2, y: 530 + a.dy, anchor: 0.5)
                let b = appear(t, at: s5 + 1.3)
                line(attributed("github.com/Amirkapasov/broom", helvetica("", 15), grayInk.withAlphaComponent(b.alpha)),
                     x: VW / 2, y: 566 + b.dy, anchor: 0.5)
            }
        }
    }

    let framesDir = outDir.appendingPathComponent(storyboardOnly ? "storyboard" : "frames", isDirectory: true)
    try? FileManager.default.removeItem(at: framesDir)
    try! FileManager.default.createDirectory(at: framesDir, withIntermediateDirectories: true)

    if storyboardOnly {
        // The skill: show new scenes as stills with timestamps before rendering.
        for t in [0.5, 3.2, 4.6, 7.0, 9.6, 11.2, 13.8, 17.0, 19.6, 21.5] {
            savePNG(frame(t), framesDir.appendingPathComponent(String(format: "%05.2f.png", t)))
        }
        print("storyboard in \(framesDir.path)")
        return
    }

    // Sound effect cues for sfx.sh: whoosh on scene in/out, clicks on list items and UI clicks,
    // ticks on labels and letters, a fill/pop on the circle, a chime on the final line.
    var sfx: [(String, Double)] = [("whoosh", slide1), ("click", editTime(T.clickMenu1)), ("click", editTime(T.clickTidyButton)),
                                   ("click", editTime(T.clickTidy)), ("whoosh", editTime(T.flyStart)),
                                   ("whoosh", s3), ("pop", s3 + 1.1), ("whoosh", s4), ("click", editTime(T.clickTrash)), ("whoosh", s5)]
    sfx += (0..<5).map { ("tick1", s3 + 1.9 + Double($0) * 0.2) }
    sfx += (0..<4).map { ("click", slide4 + 1.3 + Double($0) * 0.2) }
    sfx += (0..<5).map { ("tick1", s5 + 0.2 + Double($0) * 0.1) }
    sfx.append(("ding", s5 + 1.0))
    try! (sfx.map { "\($0.0) \(String(format: "%.3f", $0.1))" }.joined(separator: "\n") + "\n")
        .write(to: outDir.appendingPathComponent("sfx.txt"), atomically: true, encoding: .utf8)

    let total = Int(end * fps)
    for f in 0..<total {
        savePNG(frame(Double(f) / fps), framesDir.appendingPathComponent(String(format: "%04d.png", f)))
        if f % 60 == 0 { print("frame \(f)/\(total)") }
    }
    _ = s1
    print("done: \(total) frames in \(framesDir.path)")
}
