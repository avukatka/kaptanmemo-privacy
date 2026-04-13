import SpriteKit
import AVFoundation

// MARK: - Main Menu Scene
final class MenuScene: SKScene {
    private weak var playerNameLabel: SKLabelNode?
    private var menuWaterY: CGFloat = 0
    private var lastUpdateTime: TimeInterval = 0
    private var cloudNodes: [SKSpriteNode] = []
    private var islandNodes: [SKCropNode] = []
    private var seabedNodes: [SKNode] = []

    private var tutorialContainer: SKNode?
    private var tutorialPhase = 0
    private var tutorialActive = true

    private var ambientPlayer: AVAudioPlayer?

    override func didMove(to view: SKView) {
        anchorPoint = CGPoint(x: 0, y: 0)
        backgroundColor = UIColor(red: 0.08, green: 0.28, blue: 0.58, alpha: 1)
        setupBackground()
        setupDemoParade()
        setupTitle()
        setupStartButton()
        setupHighScore()
        setupSignature()
        observeGameCenter()
        run(.sequence([.wait(forDuration: 0.4), .run { [weak self] in self?.runTutorial() }]))
        GameControllerManager.shared.startListening()
        startAmbientSound()
    }

    override func willMove(from view: SKView) {
        GameControllerManager.shared.stopListening()
        ambientPlayer?.stop()
        ambientPlayer = nil
    }

    // MARK: - Ambient
    private func startAmbientSound() {
        guard let url = Bundle.main.url(forResource: "seagull", withExtension: "mp3"),
              let p   = try? AVAudioPlayer(contentsOf: url) else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        p.numberOfLoops = -1
        p.volume = 0.65
        p.prepareToPlay()
        p.play()
        ambientPlayer = p
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Background
    private func setupBackground() {
        menuWaterY = size.height * 0.55
        let sky = SKSpriteNode(color: UIColor(red: 0.45, green: 0.72, blue: 0.95, alpha: 1),
                               size: CGSize(width: size.width, height: size.height * 0.45))
        sky.anchorPoint = CGPoint(x: 0, y: 0)
        sky.position    = CGPoint(x: 0, y: menuWaterY)
        sky.zPosition   = -5
        addChild(sky)

        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: menuWaterY))
        let steps = 30
        for i in 0...steps {
            let x = CGFloat(i) * size.width / CGFloat(steps)
            let y = menuWaterY + sin(CGFloat(i) * .pi / 4) * 9
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: size.width, y: 0))
        path.addLine(to: CGPoint(x: 0, y: 0))
        path.closeSubpath()
        let ocean = SKShapeNode(path: path)
        ocean.fillColor   = UIColor(red: 0.08, green: 0.28, blue: 0.58, alpha: 1)
        ocean.strokeColor = UIColor(red: 0.3, green: 0.65, blue: 0.95, alpha: 0.8)
        ocean.lineWidth   = 3
        ocean.zPosition   = -4
        addChild(ocean)

        let foam = SKSpriteNode(color: UIColor(red: 0.94, green: 0.99, blue: 1.0, alpha: 0.8),
                                size: CGSize(width: size.width, height: 6))
        foam.anchorPoint = CGPoint(x: 0, y: 0.5)
        foam.position = CGPoint(x: 0, y: menuWaterY + 3)
        foam.zPosition = -3
        addChild(foam)

        let horizon = SKSpriteNode(color: UIColor(red: 0.96, green: 0.99, blue: 1.0, alpha: 0.95),
                                   size: CGSize(width: size.width, height: 2))
        horizon.anchorPoint = CGPoint(x: 0, y: 0.5)
        horizon.position = CGPoint(x: 0, y: menuWaterY + 8)
        horizon.zPosition = -2
        addChild(horizon)

        for _ in 0..<5 { spawnMenuCloud(fromRight: false) }
        for _ in 0..<2 { spawnMenuIsland(fromRight: false) }
        for _ in 0..<7 { spawnSeabedStrip(fromRight: false) }
    }

    private func spawnMenuCloud(fromRight: Bool) {
        let texture = SpriteFactory.randomCloud()
        let texSize = texture.size()
        let width = CGFloat.random(in: 90...180)
        let height = max(28, width * (texSize.height / max(texSize.width, 1)))
        let cloud = SKSpriteNode(texture: texture, size: CGSize(width: width, height: height))
        cloud.alpha = CGFloat.random(in: 0.78...0.97)
        cloud.position = CGPoint(
            x: fromRight ? size.width + CGFloat.random(in: 80...180) : CGFloat.random(in: -40...size.width + 40),
            y: CGFloat.random(in: menuWaterY + 44...size.height - 24)
        )
        cloud.zPosition = -3
        addChild(cloud)
        cloudNodes.append(cloud)
    }

    private func spawnMenuIsland(fromRight: Bool) {
        let texture = SpriteFactory.randomIsland()
        let texSize = texture.size()
        let width = CGFloat.random(in: 180...300)
        let height = max(50, width * (texSize.height / max(texSize.width, 1)))
        let island = SKSpriteNode(texture: texture, size: CGSize(width: width, height: height))

        let crop = SKCropNode()
        crop.position = CGPoint(
            x: fromRight ? size.width + CGFloat.random(in: 140...260) : CGFloat.random(in: 80...size.width + 180),
            y: 0
        )
        crop.zPosition = -3.5

        let mask = SKSpriteNode(color: .white, size: CGSize(width: width + 80, height: size.height - menuWaterY + 120))
        mask.anchorPoint = CGPoint(x: 0.5, y: 0)
        mask.position = CGPoint(x: 0, y: menuWaterY)
        crop.maskNode = mask

        island.position = CGPoint(x: 0, y: menuWaterY + height * CGFloat.random(in: 0.14...0.20))
        crop.addChild(island)
        addChild(crop)
        islandNodes.append(crop)
    }

    private func spawnSeabedStrip(fromRight: Bool) {
        let strip = SKNode()
        let segmentCount = Int.random(in: 6...11)
        var cursorX: CGFloat = 0

        for _ in 0..<segmentCount {
            let isRock = Int.random(in: 0..<100) < 68
            let texture = isRock ? SpriteFactory.randomRock() : SpriteFactory.randomSeaweed()
            let texSize = texture.size()
            let width = isRock ? CGFloat.random(in: 30...58) : CGFloat.random(in: 20...42)
            let height = max(isRock ? 18 : 22, width * (texSize.height / max(texSize.width, 1)))
            let sprite = SKSpriteNode(texture: texture, size: CGSize(width: width, height: height))
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
            sprite.position = CGPoint(x: cursorX, y: CGFloat.random(in: 0...6))
            sprite.alpha = isRock ? 1.0 : CGFloat.random(in: 0.82...0.98)
            strip.addChild(sprite)
            cursorX += width + CGFloat.random(in: isRock ? 16...46 : 10...24)
        }

        strip.position = CGPoint(
            x: fromRight ? size.width + CGFloat.random(in: 50...180) : CGFloat.random(in: 0...size.width + 220),
            y: CGFloat.random(in: 4...16)
        )
        strip.zPosition = -1
        addChild(strip)
        seabedNodes.append(strip)
    }

    // MARK: - Title ("Captain Memo" sabit altın logo + telif)
    private func setupTitle() {
        let cx = size.width / 2

        // Ekran yüksekliğine orantılı font boyutları (400% büyütme — orijinal ~50pt)
        let titleSize: CGFloat = min(size.width * 0.14, 100)    // ≈100pt büyük ekranda
        let tapSize:   CGFloat = min(size.width * 0.032, 28)   // ≈28pt
        let ctrlSize:  CGFloat = tapSize * 0.78                // "OR CONNECT" satırı
        let subSize:   CGFloat = tapSize * 0.60                // "(Xbox or DualSense)" satırı

        // Başlık çarpası: alt kenar su çizgisinin biraz üstünde kalsın
        let titleY = size.height * 0.82

        // ── Glow katmanı ──────────────────────────────────────────────────
        let glow = SKLabelNode(fontNamed: "TimesNewRomanPS-BoldItalicMT")
        glow.text      = "Captain Memo"
        glow.fontSize  = titleSize * 1.04
        glow.fontColor = UIColor(red: 1.0, green: 0.94, blue: 0.54, alpha: 0.22)
        glow.horizontalAlignmentMode = .center
        glow.verticalAlignmentMode   = .center
        glow.position  = CGPoint(x: cx, y: titleY)
        glow.zPosition = 4
        glow.setScale(1.08)
        addChild(glow)

        // ── Gölge katmanı ─────────────────────────────────────────────────
        let shadow = SKLabelNode(fontNamed: "TimesNewRomanPS-BoldItalicMT")
        shadow.text      = "Captain Memo"
        shadow.fontSize  = titleSize
        shadow.fontColor = UIColor(red: 0.18, green: 0.08, blue: 0.0, alpha: 0.9)
        shadow.horizontalAlignmentMode = .center
        shadow.verticalAlignmentMode   = .center
        shadow.position  = CGPoint(x: cx + 4, y: titleY - 4)
        shadow.zPosition = 5
        addChild(shadow)

        // ── Ana başlık ────────────────────────────────────────────────────
        let title = SKLabelNode(fontNamed: "TimesNewRomanPS-BoldItalicMT")
        title.text      = "Captain Memo"
        title.fontSize  = titleSize
        title.fontColor = UIColor(red: 1.0, green: 0.84, blue: 0.16, alpha: 1)
        title.horizontalAlignmentMode = .center
        title.verticalAlignmentMode   = .center
        title.position  = CGPoint(x: cx, y: titleY)
        title.zPosition = 6
        addChild(title)
        title.run(.repeatForever(.sequence([
            .fadeAlpha(to: 0.88, duration: 0.7),
            .fadeAlpha(to: 1.0, duration: 0.7)
        ])))

        // ── Altın çizgi (başlık ile metinler arası ayraç) ─────────────────
        let lineY = titleY - titleSize * 0.60
        let line = SKShapeNode(rectOf: CGSize(width: size.width * 0.78, height: 3))
        line.fillColor   = UIColor(red: 1.0, green: 0.78, blue: 0.18, alpha: 0.8)
        line.strokeColor = .clear
        line.position    = CGPoint(x: cx, y: lineY)
        line.zPosition   = 6
        addChild(line)

        // ── TAP ANYWHERE TO START ─────────────────────────────────────────
        let tapY = lineY - tapSize * 0.90
        let copy = SKLabelNode(fontNamed: "Helvetica-Bold")
        copy.text      = "TAP ANYWHERE TO START"
        copy.fontSize  = tapSize
        copy.fontColor = UIColor(red: 0.96, green: 0.84, blue: 0.30, alpha: 0.95)
        copy.horizontalAlignmentMode = .center
        copy.verticalAlignmentMode   = .center
        copy.position  = CGPoint(x: cx, y: tapY)
        copy.zPosition = 6
        addChild(copy)

        // ── OR CONNECT CONTROLLER ─────────────────────────────────────────
        let ctrlY = tapY - tapSize * 0.70 - ctrlSize * 0.60
        let ctrlLbl = SKLabelNode(fontNamed: "Helvetica-Bold")
        ctrlLbl.text      = "OR CONNECT CONTROLLER"
        ctrlLbl.fontSize  = ctrlSize
        ctrlLbl.fontColor = UIColor(red: 0.62, green: 0.90, blue: 1.0, alpha: 0.92)
        ctrlLbl.horizontalAlignmentMode = .center
        ctrlLbl.verticalAlignmentMode   = .center
        ctrlLbl.position  = CGPoint(x: cx, y: ctrlY)
        ctrlLbl.zPosition = 6
        addChild(ctrlLbl)

        // ── (Xbox or DualSense) ───────────────────────────────────────────
        let subY = ctrlY - ctrlSize * 0.70 - subSize * 0.60
        let subLbl = SKLabelNode(fontNamed: "Courier")
        subLbl.text      = "(Xbox or DualSense)"
        subLbl.fontSize  = subSize
        subLbl.fontColor = UIColor(red: 0.78, green: 0.78, blue: 0.78, alpha: 0.80)
        subLbl.horizontalAlignmentMode = .center
        subLbl.verticalAlignmentMode   = .center
        subLbl.position  = CGPoint(x: cx, y: subY)
        subLbl.zPosition = 6
        addChild(subLbl)

        // ── Game Center bağlantı etiketi ──────────────────────────────────
        let playerName = SKLabelNode(fontNamed: "Courier-Bold")
        playerName.text     = "Game Center: Connecting..."
        playerName.fontSize = 14
        playerName.fontColor = UIColor(red: 0.56, green: 0.92, blue: 1.0, alpha: 0.92)
        playerName.horizontalAlignmentMode = .center
        playerName.position  = CGPoint(x: cx, y: subY - 26)
        playerName.zPosition = 6
        addChild(playerName)
        playerNameLabel = playerName
    }

    // MARK: - Start Button
    private func setupStartButton() {
        let cx = size.width / 2

        let btn = SKShapeNode(rectOf: CGSize(width: 220, height: 58), cornerRadius: 14)
        btn.fillColor   = UIColor(red: 0.64, green: 0.44, blue: 0.06, alpha: 0.86)
        btn.strokeColor = UIColor(red: 1.0, green: 0.86, blue: 0.28, alpha: 0.96)
        btn.lineWidth   = 3
        btn.name        = "startButton"
        btn.position    = CGPoint(x: cx, y: size.height * 0.46)
        btn.zPosition   = 10
        addChild(btn)
        let lbl = SKLabelNode(fontNamed: "Courier-Bold")
        lbl.text     = "▶  START!"
        lbl.fontSize = 28
        lbl.fontColor = UIColor(red: 1.0, green: 0.97, blue: 0.90, alpha: 1)
        lbl.verticalAlignmentMode = .center
        lbl.name     = "startButton"
        btn.addChild(lbl)

        btn.run(SKAction.repeatForever(SKAction.sequence([
            SKAction.scale(to: 1.06, duration: 0.6),
            SKAction.scale(to: 0.96, duration: 0.6)
        ])))

        // Kontrol ipuçları
        let hints: [(String, String)] = [
            ("STEER", "Left side joystick"),
            ("FIRE", "Right side torpedo + rocket"),
        ]
        for (i, (icon, text)) in hints.enumerated() {
            let row = SKLabelNode(fontNamed: "Courier-Bold")
            row.text      = "\(icon)  \(text)"
            row.fontSize  = 14
            row.fontColor = UIColor(red: 1.0, green: 0.90, blue: 0.42, alpha: 0.88)
            row.position  = CGPoint(x: cx, y: size.height * 0.31 - CGFloat(i) * 22)
            row.zPosition = 5
            addChild(row)
        }
    }

    // MARK: - High Score
    private func setupHighScore() {
        let best = HighScoreManager.get()
        guard best > 0 else { return }
        let lbl = SKLabelNode(fontNamed: "Courier-Bold")
        lbl.text      = "BEST: \(best)"
        lbl.fontSize  = min(size.width * 0.054, 36)
        lbl.fontColor = UIColor(red: 1.0, green: 0.8, blue: 0.2, alpha: 0.9)
        lbl.horizontalAlignmentMode = .center
        lbl.verticalAlignmentMode   = .center
        lbl.position  = CGPoint(x: size.width / 2, y: size.height * 0.14)
        lbl.zPosition = 5
        addChild(lbl)
    }

    // MARK: - "2026 By Aytug" imzası — siyah, sağ alt köşe, dikey
    private func setupSignature() {
        let lbl = SKLabelNode(fontNamed: "SnellRoundhand-Bold")
        lbl.text      = "2026  By Aytug"
        lbl.fontSize  = 16
        lbl.fontColor = UIColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.82)
        lbl.horizontalAlignmentMode = .left   // sol uç = alt nokta (rotasyondan sonra)
        lbl.verticalAlignmentMode   = .center
        // Rotasyon π/2 → x ekseni yukarı olur; x=sağ kenar, y=altta başlar
        lbl.position  = CGPoint(x: size.width - 14, y: 8)
        lbl.zRotation = .pi / 2
        lbl.zPosition = 20
        addChild(lbl)
    }

    // MARK: - Decorative submarines
    private func setupDemoParade() {
        spawnLoopingNode(texture: SpriteFactory.playerSub(),
                         size: scaled(GC.playerSize, by: 1.15),
                         start: CGPoint(x: -140, y: size.height * 0.46),
                         delta: CGVector(dx: size.width + 280, dy: 12),
                         duration: 8.0,
                         zPosition: 4)

        spawnLoopingNode(texture: SpriteFactory.enemySub(),
                         size: scaled(GC.enemySubSize, by: 1.18),
                         start: CGPoint(x: size.width + 140, y: size.height * 0.34),
                         delta: CGVector(dx: -(size.width + 280), dy: -10),
                         duration: 9.5,
                         zPosition: 4,
                         mirrored: true)

        spawnLoopingNode(texture: SpriteFactory.enemyShip(level: 4),
                         size: scaled(GC.shipSize, by: 0.9),
                         start: CGPoint(x: size.width + 180, y: size.height * 0.58),
                         delta: CGVector(dx: -(size.width + 320), dy: 0),
                         duration: 13.0,
                         zPosition: 3)

        for (index, kind) in [EnemyKind.airplane, .airplane1, .airplane2].enumerated() {
            spawnLoopingNode(texture: SpriteFactory.enemyAirplane(kind: kind),
                             size: scaled(GC.airplaneSize, by: 1.45),
                             start: CGPoint(x: size.width + 140 + CGFloat(index) * 120, y: size.height * (0.72 - CGFloat(index) * 0.04)),
                             delta: CGVector(dx: -(size.width + 320), dy: CGFloat(index.isMultiple(of: 2) ? 8 : -8)),
                             duration: 6.2 + Double(index) * 0.7,
                             zPosition: 7)
        }

        spawnLoopingNode(texture: SpriteFactory.sharkRight(),
                         size: scaled(GC.sharkSize, by: 2.0),
                         start: CGPoint(x: size.width + 120, y: size.height * 0.20),
                         delta: CGVector(dx: -(size.width + 220), dy: 0),
                         duration: 7.0,
                         zPosition: 2)

        for index in 0..<3 {
            spawnLoopingNode(texture: index.isMultiple(of: 2) ? SpriteFactory.randomLeftFish() : SpriteFactory.randomRightFish(),
                             size: scaled(GC.fishSize, by: 2.0),
                             start: CGPoint(x: -80 - CGFloat(index) * 60, y: size.height * (0.16 + CGFloat(index) * 0.05)),
                             delta: CGVector(dx: size.width + 240, dy: 0),
                             duration: 6.0 + Double(index),
                             zPosition: 2)
        }

        spawnAnimatedBird(frames: SpriteFactory.seagullFrames(),
                          size: scaled(GC.seagullSize, by: 1.8),
                          start: CGPoint(x: size.width + 80, y: size.height * 0.76),
                          delta: CGVector(dx: -(size.width + 180), dy: 8),
                          duration: 8.0)

        spawnAnimatedBird(frames: SpriteFactory.flamingoFrames(),
                          size: scaled(GC.flamingoSize, by: 1.25),
                          start: CGPoint(x: size.width + 120, y: size.height * 0.66),
                          delta: CGVector(dx: -(size.width + 220), dy: -6),
                          duration: 9.5)

        spawnAnimatedBird(frames: SpriteFactory.flamingoRightFrames(),
                          size: scaled(GC.flamingoSize, by: 1.25),
                          start: CGPoint(x: -120, y: size.height * 0.60),
                          delta: CGVector(dx: size.width + 220, dy: 10),
                          duration: 9.0)

        // ── Boss'lar ─────────────────────────────────────────────────────────
        let bossSize = CGSize(width: 190, height: 76)

        // Gemi boss (sağdan sola, su yüzeyinde)
        spawnLoopingNode(texture: SpriteFactory.levelBossTexture(index: 1),
                         size: bossSize,
                         start: CGPoint(x: size.width + 220, y: menuWaterY + 38),
                         delta: CGVector(dx: -(size.width + 440), dy: 0),
                         duration: 11.0,
                         zPosition: 5)

        // Uçak boss (sağdan sola, gökyüzünde)
        spawnLoopingNode(texture: SpriteFactory.levelBossTexture(index: 3),
                         size: bossSize,
                         start: CGPoint(x: size.width + 220, y: size.height * 0.82),
                         delta: CGVector(dx: -(size.width + 440), dy: 0),
                         duration: 9.5,
                         zPosition: 7)

        // Denizaltı boss (soldan sağa, su altında — aynalı)
        spawnLoopingNode(texture: SpriteFactory.levelBossTexture(index: 14),
                         size: bossSize,
                         start: CGPoint(x: size.width + 220, y: menuWaterY * 0.42),
                         delta: CGVector(dx: -(size.width + 440), dy: 0),
                         duration: 14.0,
                         zPosition: 4)

        // ── Level düşmanları (Na spriteları) ─────────────────────────────────
        let levelEnemySize = CGSize(width: 140, height: 56)
        let levelPairs: [(index: Int, y: CGFloat, mirrored: Bool, dur: Double)] = [
            (2,  menuWaterY + 28,        false, 10.0),  // gemi
            (5,  size.height * 0.75,     false,  7.5),  // uçak
            (8,  menuWaterY + 28,        true,  12.0),  // gemi soldan
            (12, size.height * 0.68,     true,   8.5),  // uçak soldan
            (14, menuWaterY * 0.30,      false, 13.0),  // denizaltı
        ]
        for pair in levelPairs {
            let fromRight = !pair.mirrored
            let startX: CGFloat = fromRight ? size.width + 160 : -160
            let dx: CGFloat     = fromRight ? -(size.width + 320) : (size.width + 320)
            spawnLoopingNode(texture: SpriteFactory.levelEnemyTexture(index: pair.index),
                             size: levelEnemySize,
                             start: CGPoint(x: startX, y: pair.y),
                             delta: CGVector(dx: dx, dy: 0),
                             duration: pair.dur,
                             zPosition: 4,
                             mirrored: pair.mirrored)
        }

        // ── Ateş efektleri (torpido / füze / boss bombası) ───────────────────
        startDemoShootingLoop()
    }

    // Periyodik olarak rastgele mermi / torpido / bomba fırlatır
    private func startDemoShootingLoop() {
        run(.repeatForever(.sequence([
            .wait(forDuration: 1.8),
            .run { [weak self] in self?.spawnDemoShot() }
        ])), withKey: "demoShooting")
    }

    private func spawnDemoShot() {
        let type = Int.random(in: 0...2)
        switch type {
        case 0: spawnDemoTorpedo()
        case 1: spawnDemoMissile()
        default: spawnDemoBomb()
        }
    }

    // Torpido — soldan sağa, su altında
    private func spawnDemoTorpedo() {
        let tex  = SpriteFactory.torpedo()   // "torpedo_player"
        let node = SKSpriteNode(texture: tex,
                                size: CGSize(width: 50, height: 17))
        node.position  = CGPoint(x: -30,
                                 y: CGFloat.random(in: menuWaterY * 0.15...menuWaterY * 0.80))
        node.zPosition = 6
        node.color     = UIColor(red: 0.5, green: 0.85, blue: 1.0, alpha: 1)
        node.colorBlendFactor = 0.35
        addChild(node)
        let dist = size.width + 80
        node.run(.sequence([
            .moveBy(x: dist, y: 0, duration: dist / 320.0),
            .removeFromParent()
        ]))
    }

    // Füze — sağdan sola çapraz, gökyüzünde
    private func spawnDemoMissile() {
        let tex  = SpriteFactory.missileLeft()   // "missile_sol"
        let node = SKSpriteNode(texture: tex,
                                size: CGSize(width: 54, height: 18))
        let startY = CGFloat.random(in: menuWaterY + 40...size.height - 40)
        node.position  = CGPoint(x: size.width + 30, y: startY)
        node.zPosition = 6
        node.zRotation = CGFloat.random(in: -0.3...0.1)
        addChild(node)
        let dist = size.width + 80
        node.run(.sequence([
            .moveBy(x: -dist, y: CGFloat.random(in: -60...60), duration: dist / 400.0),
            .removeFromParent()
        ]))
    }

    // Boss bombası — yukarıdan aşağı, denizin içine
    private func spawnDemoBomb() {
        let tex  = SpriteFactory.depthCharge()   // programatik çizim
        let node = SKSpriteNode(texture: tex,
                                size: GC.bossBombSize)
        node.position  = CGPoint(x: CGFloat.random(in: size.width * 0.2...size.width * 0.8),
                                 y: menuWaterY + 50)
        node.zPosition = 6
        addChild(node)
        let dropDist: CGFloat = menuWaterY * 0.7
        node.run(.sequence([
            .moveBy(x: 0, y: -dropDist, duration: dropDist / 160.0),
            .removeFromParent()
        ]))
    }

    private func spawnLoopingNode(texture: SKTexture,
                                  size: CGSize,
                                  start: CGPoint,
                                  delta: CGVector,
                                  duration: TimeInterval,
                                  zPosition: CGFloat,
                                  mirrored: Bool = false) {
        let node = SKSpriteNode(texture: texture, size: size)
        node.position = start
        node.zPosition = zPosition
        if mirrored { node.xScale = -1 }
        addChild(node)
        node.run(.repeatForever(.sequence([
            .moveBy(x: delta.dx, y: delta.dy, duration: duration),
            .move(to: start, duration: 0)
        ])))
    }

    private func spawnAnimatedBird(frames: [SKTexture],
                                   size: CGSize,
                                   start: CGPoint,
                                   delta: CGVector,
                                   duration: TimeInterval) {
        guard let first = frames.first else { return }
        let node = SKSpriteNode(texture: first, size: size)
        node.position = start
        node.zPosition = 7
        addChild(node)
        node.run(.repeatForever(.animate(with: frames, timePerFrame: 0.09, resize: false, restore: false)))
        node.run(.repeatForever(.sequence([
            .group([
                .moveBy(x: delta.dx, y: delta.dy, duration: duration),
                .sequence([
                    .moveBy(x: 0, y: 8, duration: duration * 0.5),
                    .moveBy(x: 0, y: -8, duration: duration * 0.5)
                ])
            ]),
            .move(to: start, duration: 0)
        ])))
    }

    private func scaled(_ size: CGSize, by factor: CGFloat) -> CGSize {
        CGSize(width: size.width * factor, height: size.height * factor)
    }

    private func observeGameCenter() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleHallSnapshot(_:)),
            name: GameCenterManager.hallOfFameDidUpdate,
            object: nil
        )
        renderPlayerName(GameCenterManager.shared.latestSnapshot)
    }

    @objc private func handleHallSnapshot(_ notification: Notification) {
        guard let snapshot = notification.object as? HallOfFameSnapshot else { return }
        renderPlayerName(snapshot)
    }

    private func renderPlayerName(_ snapshot: HallOfFameSnapshot) {
        if let name = snapshot.localPlayerName, snapshot.isAuthenticated {
            playerNameLabel?.text = "Game Center: \(name)"
        } else if snapshot.isAuthenticated {
            playerNameLabel?.text = "Game Center connected"
        } else {
            playerNameLabel?.text = "Game Center sign-in recommended"
        }
    }

    override func update(_ currentTime: TimeInterval) {
        // ── Game Controller: menüde herhangi bir tuşa basılınca ──────────────
        let gc = GameControllerManager.shared
        if gc.anyActionPressed {
            gc.clearActionPressed()
            if tutorialActive {
                advanceTutorial()   // tutorial gösteriliyorsa bir sonraki adıma geç
            } else {
                startGame()         // tutorial bittiyse oyunu başlat
            }
        }

        let dt: TimeInterval
        if lastUpdateTime == 0 {
            dt = 1.0 / 60.0
        } else {
            dt = min(1.0 / 20.0, currentTime - lastUpdateTime)
        }
        lastUpdateTime = currentTime
        let dx = CGFloat(dt) * GC.scrollSpeed

        for (index, cloud) in cloudNodes.enumerated().reversed() {
            cloud.position.x -= dx * 0.4
            if cloud.position.x < -200 {
                cloud.removeFromParent()
                cloudNodes.remove(at: index)
                spawnMenuCloud(fromRight: true)
            }
        }

        for (index, island) in islandNodes.enumerated().reversed() {
            island.position.x -= dx * 0.22
            if island.position.x < -260 {
                island.removeFromParent()
                islandNodes.remove(at: index)
                spawnMenuIsland(fromRight: true)
            }
        }

        for (index, strip) in seabedNodes.enumerated().reversed() {
            strip.position.x -= dx * 0.85
            if strip.position.x < -260 {
                strip.removeFromParent()
                seabedNodes.remove(at: index)
                spawnSeabedStrip(fromRight: true)
            }
        }
    }

    // MARK: - Touch (iOS) / Controller (tvOS)
    #if os(iOS)
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let loc = touch.location(in: self)
        let nodes = self.nodes(at: loc)

        // SKIP button during tutorial
        if nodes.contains(where: { $0.name == "skipTutorial" }) {
            endTutorial()
            return
        }

        // During tutorial, tap advances to next phase
        if tutorialActive {
            advanceTutorial()
            return
        }

        // Normal start
        let tappedStart = nodes.contains(where: { $0.name == "startButton" })
        if tappedStart || !tutorialActive {
            startGame()
        }
    }
    #endif  // os(iOS)

    #if os(tvOS)
    // tvOS: game controller butonu ile oyunu başlat
    override func update(_ currentTime: TimeInterval) {
        let gc = GameControllerManager.shared
        if gc.anyActionPressed {
            gc.clearActionPressed()
            if tutorialActive {
                advanceTutorial()
            } else {
                startGame()
            }
        }
        if gc.pauseRequested {
            gc.clearPauseRequest()
            // Menüde pause yok — yok say
        }
    }
    #endif  // os(tvOS)

    private func startGame() {
        SoundManager.shared.setAudioSuspended(false)
        let scene = GameScene(size: size)
        scene.scaleMode = .resizeFill
        view?.presentScene(scene, transition: SKTransition.doorway(withDuration: 1.2))
    }

    // MARK: - Tutorial

    private func runTutorial() {
        tutorialActive = true
        tutorialPhase = 0

        let overlay = SKNode()
        overlay.zPosition = 50
        overlay.name = "tutorialOverlay"
        overlay.alpha = 0
        addChild(overlay)
        tutorialContainer = overlay

        // Semi-dark background (so parade is still faintly visible)
        let bg = SKSpriteNode(color: UIColor(red: 0.01, green: 0.04, blue: 0.12, alpha: 0.86),
                              size: size)
        bg.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        bg.position = CGPoint(x: size.width / 2, y: size.height / 2)
        bg.zPosition = -1
        overlay.addChild(bg)

        // HOW TO PLAY header — stays throughout all phases
        let howLbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        howLbl.text = "HOW TO PLAY"
        howLbl.fontSize = min(size.width * 0.116, 52)
        howLbl.fontColor = UIColor(red: 1.0, green: 0.93, blue: 0.28, alpha: 1)
        howLbl.horizontalAlignmentMode = .center
        howLbl.verticalAlignmentMode = .center
        howLbl.position = CGPoint(x: size.width / 2, y: size.height / 2)
        howLbl.name = "howToPlayHeader"
        overlay.addChild(howLbl)

        // SKIP button — top right
        let skipBg = SKShapeNode(rectOf: CGSize(width: 64, height: 26), cornerRadius: 8)
        skipBg.fillColor = UIColor(white: 0.15, alpha: 0.80)
        skipBg.strokeColor = UIColor(white: 0.55, alpha: 0.50)
        skipBg.position = CGPoint(x: size.width - 44, y: size.height - 20)
        skipBg.name = "skipTutorial"
        overlay.addChild(skipBg)
        let skipLbl = SKLabelNode(fontNamed: "Courier-Bold")
        skipLbl.text = "SKIP ›"; skipLbl.fontSize = 11
        skipLbl.fontColor = UIColor(white: 0.78, alpha: 0.90)
        skipLbl.verticalAlignmentMode = .center
        skipLbl.name = "skipTutorial"
        skipBg.addChild(skipLbl)

        // Phase dot indicators — bottom center
        for i in 0..<3 {
            let dot = SKShapeNode(circleOfRadius: 5)
            dot.fillColor = i == 0 ? UIColor(red: 1.0, green: 0.93, blue: 0.28, alpha: 1) : UIColor(white: 0.4, alpha: 0.6)
            dot.strokeColor = .clear
            dot.position = CGPoint(x: size.width / 2 + CGFloat(i - 1) * 18, y: 18)
            dot.name = "phaseDot\(i)"
            overlay.addChild(dot)
        }

        overlay.run(.fadeIn(withDuration: 0.30))

        // Start phase 1 after overlay fades in
        overlay.run(.sequence([
            .wait(forDuration: 0.35),
            .run { [weak self] in self?.showTutorialPhase1() }
        ]))
    }

    // MARK: Tutorial phase dot update
    private func updatePhaseDots(_ active: Int) {
        guard let overlay = tutorialContainer else { return }
        for i in 0..<3 {
            if let dot = overlay.childNode(withName: "phaseDot\(i)") as? SKShapeNode {
                dot.fillColor = i == active
                    ? UIColor(red: 1.0, green: 0.93, blue: 0.28, alpha: 1)
                    : UIColor(white: 0.4, alpha: 0.6)
            }
        }
    }

    // MARK: - Tutorial Phase 1: Steer & Fire Missile
    private func showTutorialPhase1() {
        guard let overlay = tutorialContainer else { return }
        tutorialPhase = 1
        updatePhaseDots(0)

        overlay.childNode(withName: "phaseContent")?.removeFromParent()
        let content = SKNode(); content.name = "phaseContent"; overlay.addChild(content)

        let cx = size.width / 2
        let waterY = menuWaterY

        // Subtitle
        let subtitle = SKLabelNode(fontNamed: "Courier-Bold")
        subtitle.text = "STEER  &  FIRE  MISSILE"
        subtitle.fontSize = min(size.width * 0.036, 13)
        subtitle.fontColor = UIColor(red: 0.72, green: 0.92, blue: 1.0, alpha: 0.90)
        subtitle.position = CGPoint(x: cx, y: size.height - 46)
        subtitle.horizontalAlignmentMode = .center
        content.addChild(subtitle)

        // Water line
        let waterLine = SKSpriteNode(color: UIColor(red: 0.3, green: 0.65, blue: 0.95, alpha: 0.45),
                                     size: CGSize(width: size.width, height: 2))
        waterLine.anchorPoint = CGPoint(x: 0, y: 0.5)
        waterLine.position = CGPoint(x: 0, y: waterY)
        waterLine.zPosition = 1
        content.addChild(waterLine)

        // HUD button positions — actual game coordinates
        let margin: CGFloat = 24; let btnR: CGFloat = 38
        let torpedoPos = CGPoint(x: size.width - margin - btnR, y: margin + btnR)
        let missilePos = CGPoint(x: size.width - margin - btnR * 3, y: margin + btnR + 15)
        let joystickPos = CGPoint(x: margin + 60, y: margin + 60)

        // Replica buttons (oyundaki konumda)
        let joystickNode = makeJoystickDemo()
        joystickNode.position = joystickPos
        content.addChild(joystickNode)
        let missileBtnNode = tutFireButton(at: missilePos, radius: btnR, emoji: "🚀")
        content.addChild(missileBtnNode)
        let torpedoBtnNode = tutFireButton(at: torpedoPos, radius: btnR,
                                           texture: SpriteFactory.torpedo(),
                                           textureSize: CGSize(width: btnR * 1.25, height: btnR * 0.42))
        content.addChild(torpedoBtnNode)

        // Glow rings (başlangıçta gizli)
        let joystickGlow = tutGlowRing(radius: 40, color: UIColor(red: 1.0, green: 0.93, blue: 0.28, alpha: 0.9))
        joystickGlow.position = joystickPos; joystickGlow.alpha = 0
        content.addChild(joystickGlow)
        let missileGlow = tutGlowRing(radius: btnR + 5, color: UIColor(red: 0.38, green: 1.0, blue: 0.58, alpha: 0.9))
        missileGlow.position = missilePos; missileGlow.alpha = 0
        content.addChild(missileGlow)

        // Player submarine (su altında, sol taraf)
        let subY = waterY * 0.60
        let subStartX = size.width * 0.20
        let playerSub = SKSpriteNode(texture: SpriteFactory.playerSub(), size: CGSize(width: 100, height: 40))
        playerSub.position = CGPoint(x: subStartX, y: subY)
        playerSub.zPosition = 6; playerSub.name = "tutSub"
        content.addChild(playerSub)

        // Enemy airplane (gökyüzünde, sağ taraf)
        let planeX = size.width * 0.68
        let planeY = waterY + (size.height - waterY) * 0.42
        let plane = SKSpriteNode(texture: SpriteFactory.enemyAirplane(kind: .airplane),
                                 size: CGSize(width: 72, height: 40))
        plane.position = CGPoint(x: planeX, y: planeY)
        plane.xScale = -1; plane.zPosition = 6; plane.alpha = 0
        content.addChild(plane)

        // Füze (başlangıçta gizli)
        let missile = SKSpriteNode(texture: SpriteFactory.missile(), size: CGSize(width: 54, height: 18))
        missile.position = CGPoint(x: subStartX + 55, y: subY + 10)
        missile.zPosition = 7; missile.alpha = 0
        content.addChild(missile)

        // Bonus kutusu (başlangıçta gizli)
        let bonusBox = SKSpriteNode(texture: SpriteFactory.bonusBoxTexture(isPlane: true),
                                    size: CGSize(width: 32, height: 32))
        bonusBox.position = CGPoint(x: planeX, y: planeY)
        bonusBox.zPosition = 7; bonusBox.alpha = 0; bonusBox.name = "tutBonusBox"
        content.addChild(bonusBox)

        // STEER / FIRE etiketleri
        let steerLbl = tutLabel("STEER", pos: CGPoint(x: joystickPos.x, y: joystickPos.y + 54),
                                color: UIColor(red: 1.0, green: 0.93, blue: 0.28, alpha: 1))
        content.addChild(steerLbl)
        let fireLbl = tutLabel("FIRE", pos: CGPoint(x: missilePos.x, y: missilePos.y + 54),
                               color: UIColor(red: 0.38, green: 1.0, blue: 0.58, alpha: 1))
        content.addChild(fireLbl)

        // ── Orchestration ──────────────────────────────────────────────────────
        content.run(.sequence([
            // Uçak belirir
            .wait(forDuration: 0.3),
            .run { plane.run(.fadeIn(withDuration: 0.3)) },

            // STEER: joystick parlar
            .wait(forDuration: 0.5),
            .run {
                joystickGlow.run(.sequence([.fadeIn(withDuration: 0.2), .repeatForever(.sequence([
                    .scale(to: 1.18, duration: 0.38), .scale(to: 0.92, duration: 0.38)]))]))
                steerLbl.run(.fadeIn(withDuration: 0.2))
            },
            .wait(forDuration: 0.3),
            .run { [weak self] in
                guard let self else { return }
                self.animateJoystickDemo(joystickNode, submarine: playerSub, waterY: waterY)
            },

            // Joystick söner, füze butonu parlar
            .wait(forDuration: 2.0),
            .run {
                joystickGlow.removeAllActions(); joystickGlow.run(.fadeOut(withDuration: 0.25))
                steerLbl.run(.fadeOut(withDuration: 0.25))
                playerSub.run(.move(to: CGPoint(x: self.size.width * 0.24, y: subY), duration: 0.3))
            },
            .wait(forDuration: 0.4),
            .run {
                missileGlow.run(.sequence([.fadeIn(withDuration: 0.2), .repeatForever(.sequence([
                    .scale(to: 1.18, duration: 0.38), .scale(to: 0.92, duration: 0.38)]))]))
                fireLbl.run(.fadeIn(withDuration: 0.2))
            },

            // Füze ateşlenir
            .wait(forDuration: 1.0),
            .run {
                missileGlow.removeAllActions(); missileGlow.run(.fadeOut(withDuration: 0.15))
                fireLbl.run(.fadeOut(withDuration: 0.15))
                missile.alpha = 1
                let dx = planeX - (self.size.width * 0.24 + 55)
                let dy = planeY - (subY + 10)
                missile.run(.sequence([
                    .group([
                        .moveBy(x: dx, y: dy, duration: 0.6),
                        .sequence([.rotate(toAngle: .pi/4, duration: 0.1),
                                   .rotate(toAngle: 0, duration: 0.25),
                                   .rotate(toAngle: -.pi/8, duration: 0.25)])
                    ]),
                    .fadeOut(withDuration: 0.05)
                ]))
            },

            // Uçak patlar
            .wait(forDuration: 0.62),
            .run { [weak self] in
                guard let self else { return }
                plane.run(.sequence([
                    .group([.scale(to: 1.6, duration: 0.10), .fadeOut(withDuration: 0.14)]),
                    .removeFromParent()
                ]))
                self.spawnTutorialExplosion(at: CGPoint(x: planeX, y: planeY), in: content,
                                            radius: 28, color: UIColor(red: 1.0, green: 0.6, blue: 0.1, alpha: 1))
            },

            // Bonus kutusu AŞAĞI düşer (gökyüzünden suya)
            .wait(forDuration: 0.28),
            .run {
                bonusBox.position = CGPoint(x: planeX, y: planeY)
                bonusBox.alpha = 1
                let targetBoxY = waterY * 0.80   // suya dalar
                bonusBox.run(.sequence([
                    .moveTo(y: targetBoxY, duration: 1.1),   // serbest düşüş
                    .repeatForever(.sequence([               // suda sallanır
                        .rotate(byAngle: 0.06, duration: 0.3),
                        .rotate(byAngle: -0.06, duration: 0.3)
                    ]))
                ]))
            },

            // Denizaltı yatay ilerler (su içinde kalır)
            .wait(forDuration: 0.85),
            .run { playerSub.run(.move(to: CGPoint(x: planeX, y: subY), duration: 0.85)) },

            // Kutu toplanır → ödül
            .wait(forDuration: 0.9),
            .run { [weak self] in
                guard let self else { return }
                bonusBox.removeAllActions()
                bonusBox.run(.sequence([
                    .group([.scale(to: 1.9, duration: 0.12), .fadeOut(withDuration: 0.14)]),
                    .removeFromParent()
                ]))
                let picks = [("❤ +1 LIFE",        UIColor(red: 1.0, green: 0.38, blue: 0.38, alpha: 1)),
                             ("🚀 +25 MISSILES",   UIColor(red: 0.38, green: 1.0, blue: 0.58, alpha: 1)),
                             ("🐟 +25 TORPEDOES",  UIColor(red: 0.38, green: 0.78, blue: 1.0, alpha: 1))]
                let p = picks[Int.random(in: 0..<3)]
                let reward = SKLabelNode(fontNamed: "MarkerFelt-Wide")
                reward.text = p.0; reward.fontSize = 19; reward.fontColor = p.1
                reward.position = CGPoint(x: planeX, y: subY + 28)
                reward.horizontalAlignmentMode = .center; reward.alpha = 0
                content.addChild(reward)
                reward.run(.sequence([
                    .fadeIn(withDuration: 0.18),
                    .group([.moveBy(x: 0, y: 32, duration: 0.7), .fadeOut(withDuration: 0.7)]),
                    .removeFromParent()
                ]))
            },

            // → Phase 2
            .wait(forDuration: 1.5),
            .run { [weak self] in self?.showTutorialPhase2() }
        ]))
    }

    // MARK: Joystick + denizaltı animasyonu
    private func animateJoystickDemo(_ joyNode: SKNode, submarine: SKSpriteNode, waterY: CGFloat) {
        guard let thumb = joyNode.childNode(withName: "joyThumb") as? SKShapeNode else { return }
        let subStartX = submarine.position.x
        let subStartY = submarine.position.y
        let maxOff: CGFloat = 14

        let moves: [(CGFloat, CGFloat, TimeInterval)] = [
            ( maxOff,    0,    0.38),
            (    0,  maxOff,   0.38),
            (-maxOff,    0,    0.38),
            (    0, -maxOff,   0.38),
            (    0,      0,    0.28)
        ]
        var thumbActions: [SKAction] = []
        var subActions: [SKAction] = []
        for (dx, dy, dur) in moves {
            thumbActions.append(.move(to: CGPoint(x: dx, y: dy), duration: dur))
            let newY = max(10, min(waterY - 12, subStartY + dy * 5))
            subActions.append(.move(to: CGPoint(x: subStartX + dx * 5, y: newY), duration: dur))
        }
        thumb.run(.sequence(thumbActions))
        submarine.run(.sequence(subActions))
    }

    // MARK: - Tutorial Phase 2: Torpedo + Enemy Sub
    private func showTutorialPhase2() {
        guard let overlay = tutorialContainer else { return }
        tutorialPhase = 2
        updatePhaseDots(1)

        overlay.childNode(withName: "phaseContent")?.removeFromParent()
        let content = SKNode(); content.name = "phaseContent"; overlay.addChild(content)

        let waterY = menuWaterY
        let subY = waterY * 0.60
        let cx = size.width / 2

        // Subtitle
        let subtitle = SKLabelNode(fontNamed: "Courier-Bold")
        subtitle.text = "TORPEDO  ATTACK"
        subtitle.fontSize = min(size.width * 0.036, 13)
        subtitle.fontColor = UIColor(red: 0.72, green: 0.92, blue: 1.0, alpha: 0.90)
        subtitle.position = CGPoint(x: cx, y: size.height - 46)
        subtitle.horizontalAlignmentMode = .center
        content.addChild(subtitle)

        // Water line
        let waterLine = SKSpriteNode(color: UIColor(red: 0.3, green: 0.65, blue: 0.95, alpha: 0.45),
                                     size: CGSize(width: size.width, height: 2))
        waterLine.anchorPoint = CGPoint(x: 0, y: 0.5)
        waterLine.position = CGPoint(x: 0, y: waterY)
        waterLine.zPosition = 1
        content.addChild(waterLine)

        // HUD buton konumları (gerçek oyun koordinatları)
        let margin: CGFloat = 24; let btnR: CGFloat = 38
        let torpedoPos = CGPoint(x: size.width - margin - btnR, y: margin + btnR)
        let missilePos = CGPoint(x: size.width - margin - btnR * 3, y: margin + btnR + 15)

        content.addChild(tutFireButton(at: torpedoPos, radius: btnR,
                                       texture: SpriteFactory.torpedo(),
                                       textureSize: CGSize(width: btnR * 1.25, height: btnR * 0.42)))
        content.addChild(tutFireButton(at: missilePos, radius: btnR, emoji: "🚀"))
        let joyReplica = makeJoystickDemo()
        joyReplica.position = CGPoint(x: margin + 60, y: margin + 60)
        content.addChild(joyReplica)

        let torpedoGlow = tutGlowRing(radius: btnR + 5, color: UIColor(red: 0.38, green: 0.78, blue: 1.0, alpha: 0.9))
        torpedoGlow.position = torpedoPos; torpedoGlow.alpha = 0
        content.addChild(torpedoGlow)
        let fireLbl = tutLabel("FIRE", pos: CGPoint(x: torpedoPos.x, y: torpedoPos.y + 54),
                               color: UIColor(red: 0.38, green: 0.78, blue: 1.0, alpha: 1))
        content.addChild(fireLbl)

        // Oyuncunun denizaltısı
        let playerSub = SKSpriteNode(texture: SpriteFactory.playerSub(), size: CGSize(width: 100, height: 40))
        playerSub.position = CGPoint(x: size.width * 0.20, y: subY)
        playerSub.zPosition = 6
        content.addChild(playerSub)

        // Düşman denizaltısı
        let enemyX = size.width * 0.68
        let enemySub = SKSpriteNode(texture: SpriteFactory.enemySub(), size: CGSize(width: 96, height: 38))
        enemySub.position = CGPoint(x: enemyX, y: subY)
        enemySub.xScale = -1; enemySub.zPosition = 6; enemySub.alpha = 0
        content.addChild(enemySub)

        // Torpido
        let torpedo = SKSpriteNode(texture: SpriteFactory.torpedo(), size: CGSize(width: 50, height: 17))
        torpedo.position = CGPoint(x: size.width * 0.26, y: subY)
        torpedo.zPosition = 7; torpedo.alpha = 0
        content.addChild(torpedo)

        content.run(.sequence([
            .wait(forDuration: 0.3),
            .run { enemySub.run(.fadeIn(withDuration: 0.4)) },
            .wait(forDuration: 0.8),
            .run {
                torpedoGlow.run(.sequence([.fadeIn(withDuration: 0.2), .repeatForever(.sequence([
                    .scale(to: 1.18, duration: 0.38), .scale(to: 0.92, duration: 0.38)]))]))
                fireLbl.run(.fadeIn(withDuration: 0.2))
            },
            .wait(forDuration: 1.0),
            .run {
                torpedoGlow.removeAllActions(); torpedoGlow.run(.fadeOut(withDuration: 0.15))
                fireLbl.run(.fadeOut(withDuration: 0.15))
                torpedo.alpha = 1
                let dx = enemyX - self.size.width * 0.26
                torpedo.run(.sequence([.moveBy(x: dx, y: 0, duration: 0.55), .fadeOut(withDuration: 0.05)]))
            },
            .wait(forDuration: 0.56),
            .run { [weak self] in
                guard let self else { return }
                enemySub.run(.sequence([
                    .group([.scale(to: 1.5, duration: 0.11), .fadeOut(withDuration: 0.16)]),
                    .removeFromParent()
                ]))
                self.spawnTutorialExplosion(at: CGPoint(x: enemyX, y: subY), in: content,
                                            radius: 22, color: UIColor(red: 0.38, green: 0.78, blue: 1.0, alpha: 1))
                let score = SKLabelNode(fontNamed: "MarkerFelt-Wide")
                score.text = "+120"; score.fontSize = 22
                score.fontColor = UIColor(red: 0.38, green: 1.0, blue: 0.58, alpha: 1)
                score.position = CGPoint(x: enemyX, y: subY); score.alpha = 0
                content.addChild(score)
                score.run(.sequence([
                    .fadeIn(withDuration: 0.15),
                    .group([.moveBy(x: 0, y: 30, duration: 0.6), .fadeOut(withDuration: 0.6)]),
                    .removeFromParent()
                ]))
            },
            .wait(forDuration: 1.5),
            .run { [weak self] in self?.showTutorialPhase3() }
        ]))
    }

    // MARK: - Tutorial Phase 3: Avoid (birds + shark)
    private func showTutorialPhase3() {
        guard let overlay = tutorialContainer else { return }
        tutorialPhase = 3
        updatePhaseDots(2)

        overlay.childNode(withName: "phaseContent")?.removeFromParent()

        let content = SKNode(); content.name = "phaseContent"; overlay.addChild(content)

        let cx = size.width / 2
        let waterY = menuWaterY

        // Subtitle
        let sub3 = SKLabelNode(fontNamed: "Courier-Bold")
        sub3.text = "WATCH OUT"
        sub3.fontSize = min(size.width * 0.080, 28)
        sub3.fontColor = UIColor(red: 1.0, green: 0.72, blue: 0.28, alpha: 0.95)
        sub3.position = CGPoint(x: cx, y: size.height / 2)
        sub3.horizontalAlignmentMode = .center
        sub3.verticalAlignmentMode = .center
        content.addChild(sub3)

        // Water line
        let waterLine = SKSpriteNode(color: UIColor(red: 0.3, green: 0.65, blue: 0.95, alpha: 0.5),
                                     size: CGSize(width: size.width, height: 2))
        waterLine.anchorPoint = CGPoint(x: 0, y: 0.5)
        waterLine.position = CGPoint(x: 0, y: waterY)
        content.addChild(waterLine)

        // Three obstacle sprites: seagull, flamingo, shark
        struct ObstacleInfo {
            let tex: SKTexture; let sz: CGSize; let xFrac: CGFloat; let yFrac: CGFloat; let pts: String; let color: UIColor
        }
        let obstacles: [ObstacleInfo] = [
            ObstacleInfo(tex: SpriteFactory.seagullFrames().first ?? SKTexture(imageNamed: "seagull"),
                         sz: CGSize(width: 50, height: 34), xFrac: 0.25, yFrac: 0.66, pts: "-20", color: UIColor(red: 1.0, green: 0.55, blue: 0.28, alpha: 1)),
            ObstacleInfo(tex: SpriteFactory.flamingoFrames().first ?? SKTexture(imageNamed: "filamingo1"),
                         sz: CGSize(width: 76, height: 40), xFrac: 0.50, yFrac: 0.74, pts: "-30", color: UIColor(red: 1.0, green: 0.55, blue: 0.28, alpha: 1)),
            ObstacleInfo(tex: SpriteFactory.sharkLeft(),
                         sz: CGSize(width: 68, height: 34), xFrac: 0.75, yFrac: 0.30, pts: "-50", color: UIColor(red: 1.0, green: 0.28, blue: 0.28, alpha: 1))
        ]

        for (i, obs) in obstacles.enumerated() {
            let sprite = SKSpriteNode(texture: obs.tex, size: obs.sz)
            sprite.position = CGPoint(x: size.width * obs.xFrac, y: size.height * obs.yFrac)
            sprite.zPosition = 5; sprite.alpha = 0
            content.addChild(sprite)

            // Red X over sprite
            let xMark = SKLabelNode(fontNamed: "MarkerFelt-Wide")
            xMark.text = "✕"
            xMark.fontSize = 32; xMark.fontColor = UIColor(red: 1.0, green: 0.20, blue: 0.20, alpha: 0.90)
            xMark.position = sprite.position
            xMark.zPosition = 7; xMark.alpha = 0
            content.addChild(xMark)

            // Penalty label
            let penLbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
            penLbl.text = obs.pts; penLbl.fontSize = 22; penLbl.fontColor = obs.color
            penLbl.position = CGPoint(x: sprite.position.x, y: sprite.position.y - obs.sz.height / 2 - 18)
            penLbl.horizontalAlignmentMode = .center
            penLbl.zPosition = 7; penLbl.alpha = 0
            content.addChild(penLbl)

            let delay = 0.3 + Double(i) * 0.22
            sprite.run(.sequence([.wait(forDuration: delay), .fadeIn(withDuration: 0.2), .sequence([.scale(to: 1.1, duration: 0.08), .scale(to: 1.0, duration: 0.08)])]))
            xMark.run(.sequence([.wait(forDuration: delay + 0.5), .fadeIn(withDuration: 0.15), .repeatForever(.sequence([.scale(to: 1.12, duration: 0.4), .scale(to: 1.0, duration: 0.4)]))]))
            penLbl.run(.sequence([.wait(forDuration: delay + 0.6), .fadeIn(withDuration: 0.15)]))
        }

        // Big AVOID label
        let avoidLbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        avoidLbl.text = "⚠  AVOID — LOSE POINTS"
        avoidLbl.fontSize = min(size.width * 0.050, 18)
        avoidLbl.fontColor = UIColor(red: 1.0, green: 0.72, blue: 0.28, alpha: 1)
        avoidLbl.position = CGPoint(x: cx, y: size.height * 0.16)
        avoidLbl.horizontalAlignmentMode = .center
        avoidLbl.alpha = 0
        content.addChild(avoidLbl)
        avoidLbl.run(.sequence([
            .wait(forDuration: 1.4),
            .fadeIn(withDuration: 0.25),
            .repeatForever(.sequence([.fadeAlpha(to: 0.5, duration: 0.55), .fadeAlpha(to: 1.0, duration: 0.55)]))
        ]))

        // TAP TO CONTINUE hint
        let tapLbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        tapLbl.text = "▶  TAP TO CONTINUE"
        tapLbl.fontSize = min(size.width * 0.042, 15)
        tapLbl.fontColor = UIColor(red: 1.0, green: 0.93, blue: 0.28, alpha: 1)
        tapLbl.position = CGPoint(x: cx, y: 26)
        tapLbl.horizontalAlignmentMode = .center
        tapLbl.alpha = 0
        content.addChild(tapLbl)
        tapLbl.run(.sequence([
            .wait(forDuration: 2.0),
            .fadeIn(withDuration: 0.3),
            .repeatForever(.sequence([.fadeAlpha(to: 0.25, duration: 0.65), .fadeAlpha(to: 1.0, duration: 0.65)]))
        ]))

        // Auto-advance after 5 seconds
        content.run(.sequence([
            .wait(forDuration: 5.0),
            .run { [weak self] in self?.endTutorial() }
        ]))
    }

    // MARK: - End Tutorial (show parade + PLAY button)
    private func endTutorial() {
        guard tutorialActive else { return }
        tutorialActive = false

        tutorialContainer?.run(.sequence([
            .fadeOut(withDuration: 0.5),
            .removeFromParent()
        ]))
        tutorialContainer = nil

        // The start button is already there from setupStartButton, pulse it more prominently
        if let btn = childNode(withName: "startButton") {
            btn.run(.sequence([
                .scale(to: 1.15, duration: 0.3),
                .repeatForever(.sequence([.scale(to: 1.12, duration: 0.6), .scale(to: 0.98, duration: 0.6)]))
            ]))
        }
    }

    // MARK: - Advance tutorial on tap
    private func advanceTutorial() {
        switch tutorialPhase {
        case 1:
            tutorialContainer?.childNode(withName: "phaseContent")?.removeAllActions()
            showTutorialPhase2()
        case 2:
            tutorialContainer?.childNode(withName: "phaseContent")?.removeAllActions()
            showTutorialPhase3()
        case 3:
            endTutorial()
        default:
            endTutorial()
        }
    }

    // MARK: - Tutorial helpers

    /// Oyundaki konumda yarı şeffaf ateş butonu replikası
    private func tutFireButton(at pos: CGPoint, radius: CGFloat, emoji: String) -> SKNode {
        let node = SKNode(); node.position = pos
        let circle = SKShapeNode(circleOfRadius: radius)
        circle.fillColor   = UIColor(red: 0.1, green: 0.5, blue: 1.0, alpha: 0.45)
        circle.strokeColor = UIColor(red: 0.4, green: 0.75, blue: 1.0, alpha: 0.75)
        circle.lineWidth   = 2
        node.addChild(circle)
        let lbl = SKLabelNode(); lbl.text = emoji; lbl.fontSize = 22
        lbl.verticalAlignmentMode = .center; lbl.horizontalAlignmentMode = .center
        node.addChild(lbl)
        return node
    }

    /// Texture tabanlı buton — gerçek oyun HUD'u ile birebir aynı görünüm
    private func tutFireButton(at pos: CGPoint, radius: CGFloat,
                               texture: SKTexture, textureSize: CGSize) -> SKNode {
        let node = SKNode(); node.position = pos
        let circle = SKShapeNode(circleOfRadius: radius)
        circle.fillColor   = UIColor(red: 0.1, green: 0.5, blue: 1.0, alpha: 0.45)
        circle.strokeColor = UIColor(red: 0.4, green: 0.75, blue: 1.0, alpha: 0.75)
        circle.lineWidth   = 2
        node.addChild(circle)
        let icon = SKSpriteNode(texture: texture, size: textureSize)
        node.addChild(icon)
        return node
    }

    /// Yanıp sönen halka — hangi butona basılacağını gösterir
    private func tutGlowRing(radius: CGFloat, color: UIColor) -> SKShapeNode {
        let ring = SKShapeNode(circleOfRadius: radius)
        ring.fillColor = .clear
        ring.strokeColor = color
        ring.lineWidth = 3.5
        ring.glowWidth = 5
        return ring
    }

    /// Standart tutorial etiketi
    private func tutLabel(_ text: String, pos: CGPoint, color: UIColor) -> SKLabelNode {
        let lbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        lbl.text = text; lbl.fontSize = 15; lbl.fontColor = color
        lbl.position = pos; lbl.horizontalAlignmentMode = .center
        lbl.alpha = 0
        return lbl
    }

    /// Oyundaki gibi patlama efekti: merkez flaş + genişleyen halka + kıvılcımlar
    private func spawnTutorialExplosion(at pos: CGPoint, in parent: SKNode, radius: CGFloat, color: UIColor) {
        let burst = SKShapeNode(circleOfRadius: radius * 0.28)
        burst.fillColor = color; burst.strokeColor = UIColor(white: 1, alpha: 0.7)
        burst.lineWidth = 2; burst.position = pos; burst.zPosition = 8
        parent.addChild(burst)
        burst.run(.sequence([
            .group([.scale(to: radius / (radius * 0.28) * 1.3, duration: 0.26),
                    .fadeOut(withDuration: 0.26)]),
            .removeFromParent()
        ]))
        let ring = SKShapeNode(circleOfRadius: radius * 0.4)
        ring.fillColor = .clear
        ring.strokeColor = UIColor(red: 1.0, green: 0.88, blue: 0.28, alpha: 0.9)
        ring.lineWidth = 3; ring.position = pos; ring.zPosition = 8
        parent.addChild(ring)
        ring.run(.sequence([
            .group([.scale(to: 2.8, duration: 0.38),
                    .sequence([.wait(forDuration: 0.10), .fadeOut(withDuration: 0.28)])]),
            .removeFromParent()
        ]))
        for i in 0..<4 {
            let angle = CGFloat(i) * .pi / 2 + .pi / 4
            let spark = SKShapeNode(rectOf: CGSize(width: 3, height: radius * 0.65))
            spark.fillColor = UIColor(red: 1.0, green: 0.82, blue: 0.28, alpha: 1)
            spark.strokeColor = .clear; spark.zRotation = angle
            spark.position = pos; spark.zPosition = 8
            parent.addChild(spark)
            spark.run(.sequence([
                .group([
                    .moveBy(x: cos(angle) * radius * 0.9,
                            y: sin(angle) * radius * 0.9, duration: 0.32),
                    .fadeOut(withDuration: 0.32)
                ]),
                .removeFromParent()
            ]))
        }
    }

    // MARK: - Joystick demo visual helper
    private func makeJoystickDemo() -> SKNode {
        let node = SKNode()
        node.position = CGPoint(x: 24 + 60, y: 24 + 60)   // varsayılan: sol alt
        let base = SKShapeNode(circleOfRadius: 34)
        base.fillColor = UIColor(white: 0.25, alpha: 0.7)
        base.strokeColor = UIColor(white: 0.6, alpha: 0.5)
        base.lineWidth = 2
        node.addChild(base)
        let thumb = SKShapeNode(circleOfRadius: 16)
        thumb.fillColor = UIColor(red: 0.38, green: 0.72, blue: 1.0, alpha: 0.9)
        thumb.strokeColor = UIColor(white: 1.0, alpha: 0.4)
        thumb.lineWidth = 1.5
        thumb.name = "joyThumb"
        node.addChild(thumb)
        return node
    }
}
