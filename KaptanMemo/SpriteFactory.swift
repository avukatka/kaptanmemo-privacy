import SpriteKit
import UIKit

// MARK: - Sprite Factory
// Gerçek asset'leri döndürür. Programatik çizim sadece missile,
// depthCharge ve ceza patlaması için korundu.
enum SpriteFactory {
    private static var cachedFrameTextures: [String: [SKTexture]] = [:]
    private static var hasPrewarmedEffects = false

    // ── Oyuncu ───────────────────────────────────────────────────────
    static func playerSub() -> SKTexture {
        SKTexture(imageNamed: "player_ship")
    }

    static func playerSubLeft() -> SKTexture {
        SKTexture(imageNamed: "player_ship_sol")
    }

    // ── Düşman gemileri (iki tip — rastgele seçilir) ─────────────────
    static func enemyShip(level: Int) -> SKTexture {
        if level <= 3 {
            return SKTexture(imageNamed: "battleship")
        }
        return Bool.random() ? SKTexture(imageNamed: "battleship")
                             : SKTexture(imageNamed: "battleship2")
    }

    // ── Düşman uçakları (4 farklı görsel) ────────────────────────────
    static func enemyAirplane(kind: EnemyKind = .airplane) -> SKTexture {
        switch kind {
        case .airplane:  return SKTexture(imageNamed: "enemy_plane")
        case .airplane1: return SKTexture(imageNamed: "enemyplane1")
        case .airplane2: return SKTexture(imageNamed: "enemyplane2")
        case .airplane3: return SKTexture(imageNamed: "enemyplane3")
        default:         return SKTexture(imageNamed: "enemy_plane")
        }
    }

    // ── Bonus kutu & can ─────────────────────────────────────────────
    /// Gemi patladığında box.png, uçak patladığında box2.png
    static func bonusBoxTexture(isPlane: Bool) -> SKTexture {
        isPlane ? SKTexture(imageNamed: "box2") : SKTexture(imageNamed: "box")
    }

    /// Can ikonesi — heart.png varsa kullan, yoksa programatik çiz
    static func heartTexture() -> SKTexture {
        if UIImage(named: "heart") != nil { return SKTexture(imageNamed: "heart") }
        return heartDrawn()
    }

    private static func heartDrawn() -> SKTexture {
        let s = CGSize(width: 30, height: 30)
        return makeTexture(size: s) { _ in
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 15, y: 26))
            path.addCurve(to: CGPoint(x: 2,  y: 12),
                          controlPoint1: CGPoint(x: 3,  y: 26),
                          controlPoint2: CGPoint(x: 2,  y: 20))
            path.addCurve(to: CGPoint(x: 15, y: 7),
                          controlPoint1: CGPoint(x: 2,  y: 4),
                          controlPoint2: CGPoint(x: 8,  y: 4))
            path.addCurve(to: CGPoint(x: 28, y: 12),
                          controlPoint1: CGPoint(x: 22, y: 4),
                          controlPoint2: CGPoint(x: 28, y: 4))
            path.addCurve(to: CGPoint(x: 15, y: 26),
                          controlPoint1: CGPoint(x: 28, y: 20),
                          controlPoint2: CGPoint(x: 27, y: 26))
            path.close()
            UIColor(red: 1.0, green: 0.18, blue: 0.25, alpha: 1).setFill()
            path.fill()
            UIColor(red: 0.6, green: 0.0, blue: 0.08, alpha: 0.6).setStroke()
            path.lineWidth = 1.5; path.stroke()
            // Parlak vurgu
            let shine = UIBezierPath(ovalIn: CGRect(x: 9, y: 11, width: 5, height: 4))
            UIColor(white: 1.0, alpha: 0.55).setFill(); shine.fill()
        }
    }

    // ── Level düşmanları (Na / Nb görselleri) ────────────────────────
    /// Na.png: level N'in normal düşmanı   (enemy_na.png şeklinde kopyalandı)
    static func levelEnemyTexture(index n: Int) -> SKTexture {
        let name = "enemy_\(n)a"
        if UIImage(named: name) != nil { return SKTexture(imageNamed: name) }
        return enemyShip(level: 1)   // fallback
    }

    /// Nb.png: level N'in boss'u
    static func levelBossTexture(index n: Int) -> SKTexture {
        let name = "enemy_\(n)b"
        if UIImage(named: name) != nil { return SKTexture(imageNamed: name) }
        return enemyShip(level: 1)   // fallback
    }

    // ── Düşman denizaltısı ───────────────────────────────────────────
    static func enemySub() -> SKTexture {
        SKTexture(imageNamed: "enemy_sub")
    }

    // ── Engeller / Canlılar ──────────────────────────────────────────
    static func sharkLeft()  -> SKTexture { SKTexture(imageNamed: "shark_left")  }
    static func sharkRight() -> SKTexture { SKTexture(imageNamed: "shark_right") }

    // Dekoratif balıklar — sol→sağ (fish1-9), sağ→sol (fish11-16)
    private static let leftFishNames  = (1...9).map  { "fish\($0)" }
    private static let rightFishNames = (11...16).map { "fish\($0)" }
    private static let islandNames = (1...6).map { "ada\($0)" }
    private static let cloudNames = (1...10).map { "bulut\($0)" }
    private static let seaweedNames = (1...9).map { "yosun\($0)" }
    private static let rockNames = (1...9).map { "kaya\($0)" }

    static func randomLeftFish()  -> SKTexture { SKTexture(imageNamed: leftFishNames.randomElement()!)  }
    static func randomRightFish() -> SKTexture { SKTexture(imageNamed: rightFishNames.randomElement()!) }
    static func randomIsland() -> SKTexture { SKTexture(imageNamed: islandNames.randomElement()!) }
    static func randomCloud() -> SKTexture { SKTexture(imageNamed: cloudNames.randomElement()!) }
    static func randomSeaweed() -> SKTexture { SKTexture(imageNamed: seaweedNames.randomElement()!) }
    static func randomRock() -> SKTexture { SKTexture(imageNamed: rockNames.randomElement()!) }

    static func seagull() -> SKTexture { seagullFrames().first ?? SKTexture(imageNamed: "seagull") }
    static func flamingo() -> SKTexture { flamingoFrames().first ?? SKTexture(imageNamed: "filamingo1") }
    static func flamingoRight() -> SKTexture { flamingoRightFrames().first ?? SKTexture(imageNamed: "filamin1") }

    // ── Silahlar ─────────────────────────────────────────────────────
    static func torpedo() -> SKTexture {
        SKTexture(imageNamed: "torpedo_player")
    }

    static func torpedoLeft() -> SKTexture {
        SKTexture(imageNamed: "torpedo_sol")
    }

    static func enemyTorpedo() -> SKTexture {
        SKTexture(imageNamed: "torpedo_enemy")
    }

    // Füze: programatik çizim (missile() tarafından fallback olarak çağrılır)
    private static func missileDrawn() -> SKTexture {
        let s = GC.missileSize
        return makeTexture(size: s) { _ in
            let pink = UIColor(red: 0.9, green: 0.5, blue: 0.1, alpha: 1)

            let body = UIBezierPath(roundedRect: CGRect(x: 3, y: 10, width: s.width - 6, height: s.height - 18), cornerRadius: 3)
            UIColor(red: 0.8, green: 0.7, blue: 0.1, alpha: 1).setFill(); body.fill()
            UIColor(red: 0.55, green: 0.45, blue: 0.05, alpha: 1).setStroke(); body.lineWidth = 1.5; body.stroke()

            let tip = UIBezierPath()
            tip.move(to: CGPoint(x: 3,         y: 12))
            tip.addLine(to: CGPoint(x: s.width / 2, y: 0))
            tip.addLine(to: CGPoint(x: s.width - 3, y: 12))
            tip.close()
            UIColor(red: 1.0, green: 0.3, blue: 0.1, alpha: 1).setFill(); tip.fill()

            let finL = UIBezierPath()
            finL.move(to:    CGPoint(x: 3,  y: s.height - 10))
            finL.addLine(to: CGPoint(x: 0,  y: s.height))
            finL.addLine(to: CGPoint(x: 4,  y: s.height - 4))
            finL.close(); pink.setFill(); finL.fill()

            let finR = UIBezierPath()
            finR.move(to:    CGPoint(x: s.width - 3, y: s.height - 10))
            finR.addLine(to: CGPoint(x: s.width,     y: s.height))
            finR.addLine(to: CGPoint(x: s.width - 4, y: s.height - 4))
            finR.close(); pink.setFill(); finR.fill()

            let flame = UIBezierPath()
            flame.move(to:    CGPoint(x: 4,         y: s.height - 5))
            flame.addQuadCurve(to: CGPoint(x: s.width - 4, y: s.height - 5),
                               controlPoint: CGPoint(x: s.width / 2, y: s.height + 8))
            UIColor(red: 1.0, green: 0.5, blue: 0.0, alpha: 0.9).setStroke()
            flame.lineWidth = 4; flame.stroke()
        }
    }

    // Su altı bombası: asset yok — programatik
    static func depthCharge() -> SKTexture {
        let s = GC.depthChargeSize
        return makeTexture(size: s) { _ in
            let body = UIBezierPath(ovalIn: CGRect(x: 2, y: 2, width: s.width - 4, height: s.height - 4))
            UIColor(red: 0.25, green: 0.25, blue: 0.3, alpha: 1).setFill(); body.fill()
            UIColor(red: 0.1,  green: 0.1,  blue: 0.15, alpha: 1).setStroke(); body.lineWidth = 2; body.stroke()
            for yb: CGFloat in [s.height * 0.3, s.height * 0.55, s.height * 0.75] {
                let band = UIBezierPath(); band.move(to: CGPoint(x: 4, y: yb)); band.addLine(to: CGPoint(x: s.width - 4, y: yb))
                UIColor(red: 0.45, green: 0.45, blue: 0.5, alpha: 1).setStroke(); band.lineWidth = 2; band.stroke()
            }
        }
    }

    // ── Patlama ───────────────────────────────────────────────────────
    // blow1-blow5: sıralı 5 kare animasyon (torpil/füze/çarpışma)
    static func explosionFrames() -> [SKTexture] {
        normalizedFrameTextures(names: ["blow2", "blow3", "blow4", "Blow5"])
    }

    static func projectileClashExplosionFrames() -> [SKTexture] {
        normalizedFrameTextures(names: ["blow2", "blow3", "blow4"])
    }

    // Tek kare fallback (GameOverScene arka plan için)
    static func explosionTexture() -> SKTexture { SKTexture(imageNamed: "blow1") }

    // Ceza patlaması (obstacle vurulunca) — programatik, mor renk
    static func penaltyExplosionFrames(count: Int = 5) -> [SKTexture] {
        let key = "penaltyExplosion:\(count)"
        if let cached = cachedFrameTextures[key] {
            return cached
        }

        let frames = (0..<count).map { i in
            let size = CGSize(width: 50, height: 50)
            return makeTexture(size: size) { _ in
                let progress  = CGFloat(i) / CGFloat(count - 1)
                let radius    = 8 + progress * 14
                let circAlpha = 1.0 - progress * 0.8
                let starAlpha = 0.9 - progress
                let r2        = radius * 1.4

                UIColor(red: 0.6, green: 0.0, blue: 1.0, alpha: circAlpha).setFill()
                UIBezierPath(ovalIn: CGRect(x: 25 - radius, y: 25 - radius,
                                             width: radius * 2, height: radius * 2)).fill()

                let star = UIBezierPath()
                for j in 0..<6 {
                    let angle = CGFloat(j) * 60 * .pi / 180
                    let px = 25 + cos(angle) * r2
                    let py = 25 + sin(angle) * r2
                    if j == 0 { star.move(to: CGPoint(x: px, y: py)) }
                    else       { star.addLine(to: CGPoint(x: px, y: py)) }
                }
                UIColor(red: 1.0, green: 0.0, blue: 0.8, alpha: starAlpha).setStroke()
                star.lineWidth = 2; star.stroke()
            }
        }
        cachedFrameTextures[key] = frames
        return frames
    }

    // Su sıçraması — programatik korundu
    static func splashFrames(count: Int = 5) -> [SKTexture] {
        let key = "splash:\(count)"
        if let cached = cachedFrameTextures[key] {
            return cached
        }

        let frames = (0..<count).map { i in
            let size = CGSize(width: 40, height: 50)
            return makeTexture(size: size) { _ in
                let progress   = CGFloat(i) / CGFloat(count - 1)
                let dropHeight = (1 - progress) * 40
                let dropAlpha  = 0.8 - progress * 0.5
                let dropColor  = UIColor(red: 0.3, green: 0.6, blue: 1.0, alpha: dropAlpha)
                for j in 0..<5 {
                    let xOff  = CGFloat(j - 2) * 7 + 20
                    let dropH = dropHeight * CGFloat.random(in: 0.5...1.0)
                    let path  = UIBezierPath()
                    path.move(to:    CGPoint(x: xOff,     y: 10))
                    path.addLine(to: CGPoint(x: xOff + 2, y: 10 - dropH))
                    dropColor.setStroke(); path.lineWidth = 3; path.stroke()
                }
            }
        }
        cachedFrameTextures[key] = frames
        return frames
    }

    // ── Animasyon frame'leri ─────────────────────────────────────────
    // Assets.xcassets'e shark_0…shark_3, seagull_0…seagull_5 vb. eklenince çalışır.
    // Kare sayısını aşağıdaki sabitlerden ayarlayın.
    private static let sharkFrameCount    = 4
    private static let seagullFrameCount  = 6
    private static let flamingoFrameNames = ["filamingo1", "filamingo2", "filamingo3", "filamingo4", "filamingo3", "filamingo2", "filamingo1"]
    private static let flamingoRightFrameNames = ["filamin1", "filamin2", "filamin3", "filamin4", "filamin5", "filamin4", "filamin3", "filamin2", "filamin1"]
    private static let planeFrameCount    = 4   // plane_0 … plane_3
    private static let heliFrameCount     = 4   // heli_0  … heli_3

    static func sharkFrames()    -> [SKTexture] { normalizedFrameTextures(names: (0..<sharkFrameCount).map { "shark_\($0)" }) }
    static func seagullFrames()  -> [SKTexture] {
        if UIImage(named: "marti_sheet") != nil {
            return verticalSpriteSheetFrames(sheetName: "marti_sheet", frameCount: 6, loopOrder: [0, 1, 2, 3, 4, 5, 4, 3, 2, 1])
        }
        return normalizedFrameTextures(names: (0..<seagullFrameCount).map { "seagull_\($0)" })
    }
    static func flamingoFrames() -> [SKTexture] {
        if UIImage(named: "flamingo_sheet") != nil {
            return verticalSpriteSheetFrames(sheetName: "flamingo_sheet", frameCount: 6, loopOrder: [0, 1, 2, 3, 4, 5, 4, 3, 2, 1])
        }
        return normalizedFrameTextures(names: flamingoFrameNames)
    }
    static func flamingoRightFrames() -> [SKTexture] {
        if UIImage(named: "flamingo_right_sheet") != nil {
            return verticalSpriteSheetFrames(sheetName: "flamingo_right_sheet", frameCount: 6, loopOrder: [0, 1, 2, 3, 4, 5, 4, 3, 2, 1])
        }
        return normalizedFrameTextures(names: flamingoRightFrameNames)
    }
    static func planeFrames()    -> [SKTexture] { normalizedFrameTextures(names: (0..<planeFrameCount).map { "plane_\($0)" }) }
    static func heliFrames()     -> [SKTexture] { normalizedFrameTextures(names: (0..<heliFrameCount).map { "heli_\($0)" }) }

    // Füze: oyuncunun yeni fuze.png asset'i; yoksa eski programatik fallback
    static func missile() -> SKTexture {
        if UIImage(named: "fuze") != nil {
            return SKTexture(imageNamed: "fuze")
        }
        return missileDrawn()
    }

    static func missileLeft() -> SKTexture {
        if UIImage(named: "missile_sol") != nil {
            return SKTexture(imageNamed: "missile_sol")
        }
        // fallback: sağ yön füzesi
        return missile()
    }

    // ── Yardımcı ─────────────────────────────────────────────────────
    private static func makeTexture(size: CGSize, draw: (CGContext) -> Void) -> SKTexture {
        let renderer = UIGraphicsImageRenderer(size: size)
        let img = renderer.image { ctx in draw(ctx.cgContext) }
        let texture = SKTexture(image: img)
        texture.filteringMode = .nearest
        return texture
    }

    private static func normalizedFrameTextures(names: [String]) -> [SKTexture] {
        let key = names.joined(separator: "|")
        if let cached = cachedFrameTextures[key] {
            return cached
        }

        let loaded: [(String, UIImage)] = names.compactMap { name in
            guard let image = UIImage(named: name) else { return nil }
            return (name, image)
        }

        guard !loaded.isEmpty else {
            let fallback = names.map { name -> SKTexture in
                let texture = SKTexture(imageNamed: name)
                texture.filteringMode = .nearest
                return texture
            }
            cachedFrameTextures[key] = fallback
            return fallback
        }

        let maxWidth = loaded.map { $0.1.size.width }.max() ?? 1
        let maxHeight = loaded.map { $0.1.size.height }.max() ?? 1
        let canvasSize = CGSize(width: maxWidth, height: maxHeight)
        let renderer = UIGraphicsImageRenderer(size: canvasSize)

        let frames = loaded.map { _, image in
            let imageSize = image.size
            let drawRect = CGRect(
                x: (canvasSize.width - imageSize.width) * 0.5,
                y: (canvasSize.height - imageSize.height) * 0.5,
                width: imageSize.width,
                height: imageSize.height
            )
            let normalized = renderer.image { _ in
                image.draw(in: drawRect)
            }
            let texture = SKTexture(image: normalized)
            texture.filteringMode = .nearest
            return texture
        }

        cachedFrameTextures[key] = frames
        return frames
    }

    private static func verticalSpriteSheetFrames(sheetName: String, frameCount: Int, loopOrder: [Int]) -> [SKTexture] {
        let key = "\(sheetName):\(frameCount):\(loopOrder.map(String.init).joined(separator: ","))"
        if let cached = cachedFrameTextures[key] {
            return cached
        }

        let baseFrames: [SKTexture]
        if let image = UIImage(named: sheetName), let cgImage = image.cgImage {
            let framePixelHeight = cgImage.height / max(frameCount, 1)
            let framePixelWidth = cgImage.width
            baseFrames = (0..<frameCount).compactMap { index in
                let cropRect = CGRect(
                    x: 0,
                    y: index * framePixelHeight,
                    width: framePixelWidth,
                    height: framePixelHeight
                )
                guard let cropped = cgImage.cropping(to: cropRect) else { return nil }
                let frameImage = UIImage(cgImage: cropped, scale: image.scale, orientation: .up)
                let cleaned = transparentizedBackground(from: frameImage)
                let texture = SKTexture(image: cleaned)
                texture.filteringMode = .nearest
                return texture
            }
        } else {
            let sheet = SKTexture(imageNamed: sheetName)
            let step = 1.0 / CGFloat(frameCount)
            baseFrames = (0..<frameCount).map { index in
                let rect = CGRect(x: 0, y: 1.0 - step * CGFloat(index + 1), width: 1.0, height: step)
                let texture = SKTexture(rect: rect, in: sheet)
                texture.filteringMode = .nearest
                return texture
            }
        }
        let frames = loopOrder.compactMap { $0 >= 0 && $0 < baseFrames.count ? baseFrames[$0] : nil }
        cachedFrameTextures[key] = frames
        return frames
    }

    private static func transparentizedBackground(from image: UIImage) -> UIImage {
        guard let cgImage = image.cgImage else { return image }
        let width = cgImage.width
        let height = cgImage.height
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * width
        let bitsPerComponent = 8
        var pixels = [UInt8](repeating: 0, count: width * height * bytesPerPixel)

        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: bitsPerComponent,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return image
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        for idx in stride(from: 0, to: pixels.count, by: bytesPerPixel) {
            let r = pixels[idx]
            let g = pixels[idx + 1]
            let b = pixels[idx + 2]
            let a = pixels[idx + 3]
            if a > 0 && r < 18 && g < 18 && b < 18 {
                pixels[idx + 3] = 0
            }
        }

        guard let output = context.makeImage() else { return image }
        return UIImage(cgImage: output, scale: image.scale, orientation: .up)
    }

    static func prewarmEffectTextures() {
        guard !hasPrewarmedEffects else { return }
        hasPrewarmedEffects = true

        let textures =
            explosionFrames() +
            projectileClashExplosionFrames() +
            penaltyExplosionFrames() +
            splashFrames()

        SKTexture.preload(textures) { }
    }
}
