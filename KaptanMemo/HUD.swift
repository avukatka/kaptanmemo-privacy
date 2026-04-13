import SpriteKit

// MARK: - HUD overlay (score, lives, buttons)
final class HUD: SKNode {

    // Score
    private let scoreBg:    SKShapeNode
    private let scoreLabel: SKLabelNode
    private let livesLabel: SKLabelNode
    private let levelLabel: SKLabelNode

    // Fire buttons
    let torpedoButton: SKShapeNode
    let missileButton: SKShapeNode
    private let torpedoAmmoLabel: SKLabelNode
    private let missileAmmoLabel: SKLabelNode

    // Joystick
    let joystick: JoystickNode

    private(set) var score: Int = 0
    private(set) var lives: Int = GC.startingLives
    private(set) var torpedoAmmo: Int = 50
    private(set) var missileAmmo: Int = 50
    private(set) var level: Int = 1

    private let btnRadius: CGFloat = 38

    // Top-left control buttons
    let soundButton: SKShapeNode
    let pauseButton: SKShapeNode
    let soundLabel: SKLabelNode
    let pauseLabel: SKLabelNode

    // Low-ammo warning labels (shown when ≤ 1/5 of starting ammo)
    private let torpedoWarnLabel: SKLabelNode
    private let missileWarnLabel: SKLabelNode
    private let ammoLowThreshold = 10   // 1/5 of 50

    // Touch identifiers for buttons
    var torpedoTouchID: ObjectIdentifier?
    var missileTouchID: ObjectIdentifier?

    override init() {
        // Sound mode button — sol üst
        soundButton = SKShapeNode(rectOf: CGSize(width: 60, height: 32), cornerRadius: 8)
        soundButton.fillColor   = UIColor(white: 0.0, alpha: 0.45)
        soundButton.strokeColor = UIColor(white: 1.0, alpha: 0.35)
        soundButton.lineWidth   = 1.5
        soundButton.name = "soundBtn"

        soundLabel = SKLabelNode(fontNamed: "Courier-Bold")
        soundLabel.fontSize = 13
        soundLabel.fontColor = UIColor(red: 0.82, green: 0.94, blue: 1.0, alpha: 0.95)
        soundLabel.horizontalAlignmentMode = .center
        soundLabel.verticalAlignmentMode   = .center
        soundLabel.text = SoundManager.shared.soundMode.icon
        soundLabel.name = "soundBtn"

        // Pause button — ses butonunun sağında
        pauseButton = SKShapeNode(rectOf: CGSize(width: 38, height: 32), cornerRadius: 8)
        pauseButton.fillColor   = UIColor(white: 0.0, alpha: 0.45)
        pauseButton.strokeColor = UIColor(white: 1.0, alpha: 0.35)
        pauseButton.lineWidth   = 1.5
        pauseButton.name = "pauseBtn"

        pauseLabel = SKLabelNode(fontNamed: "Courier-Bold")
        pauseLabel.fontSize = 16
        pauseLabel.fontColor = UIColor(red: 0.82, green: 0.94, blue: 1.0, alpha: 0.95)
        pauseLabel.horizontalAlignmentMode = .center
        pauseLabel.verticalAlignmentMode   = .center
        pauseLabel.text = "⏸"
        pauseLabel.name = "pauseBtn"
        // Score background panel
        scoreBg = SKShapeNode(rectOf: CGSize(width: 170, height: 48), cornerRadius: 12)
        scoreBg.fillColor   = UIColor(white: 0.0, alpha: 0.45)
        scoreBg.strokeColor = UIColor(white: 1.0, alpha: 0.25)
        scoreBg.lineWidth   = 1.5

        // Score text
        scoreLabel = SKLabelNode(fontNamed: "Courier-Bold")
        scoreLabel.fontSize = 18
        scoreLabel.fontColor = UIColor(red: 1.0, green: 0.95, blue: 0.3, alpha: 1)
        scoreLabel.verticalAlignmentMode   = .center
        scoreLabel.horizontalAlignmentMode = .center
        scoreLabel.text = "SCORE: 0"

        // Lives
        livesLabel = SKLabelNode(fontNamed: "Courier-Bold")
        livesLabel.fontSize = 14
        livesLabel.fontColor = UIColor(red: 1.0, green: 0.4, blue: 0.4, alpha: 1)
        livesLabel.verticalAlignmentMode   = .center
        livesLabel.horizontalAlignmentMode = .center
        livesLabel.text = String(repeating: "❤️", count: GC.startingLives)

        levelLabel = SKLabelNode(fontNamed: "Courier-Bold")
        levelLabel.fontSize = 14
        levelLabel.fontColor = UIColor(red: 0.72, green: 0.92, blue: 1.0, alpha: 0.95)
        levelLabel.verticalAlignmentMode = .center
        levelLabel.horizontalAlignmentMode = .center
        levelLabel.text = "LEVEL: 1"

        // Torpedo button (sağ alt)
        torpedoButton = SKShapeNode(circleOfRadius: 38)
        torpedoButton.fillColor   = UIColor(red: 0.1, green: 0.5, blue: 1.0, alpha: 0.6)
        torpedoButton.strokeColor = UIColor(red: 0.4, green: 0.75, blue: 1.0, alpha: 0.9)
        torpedoButton.lineWidth   = 2.5
        torpedoButton.name = "torpedoBtn"

        // Missile button (biraz üstünde)
        missileButton = SKShapeNode(circleOfRadius: 38)
        missileButton.fillColor   = UIColor(red: 0.1, green: 0.5, blue: 1.0, alpha: 0.6)
        missileButton.strokeColor = UIColor(red: 0.4, green: 0.75, blue: 1.0, alpha: 0.9)
        missileButton.lineWidth   = 2.5
        missileButton.name = "missileBtn"

        torpedoAmmoLabel = SKLabelNode(fontNamed: "Courier-Bold")
        torpedoAmmoLabel.fontSize = 16
        torpedoAmmoLabel.fontColor = UIColor(red: 1.0, green: 0.95, blue: 0.20, alpha: 1.0)
        torpedoAmmoLabel.horizontalAlignmentMode = .center
        torpedoAmmoLabel.verticalAlignmentMode = .center
        torpedoAmmoLabel.text = "50"

        missileAmmoLabel = SKLabelNode(fontNamed: "Courier-Bold")
        missileAmmoLabel.fontSize = 16
        missileAmmoLabel.fontColor = UIColor(red: 1.0, green: 0.95, blue: 0.20, alpha: 1.0)
        missileAmmoLabel.horizontalAlignmentMode = .center
        missileAmmoLabel.verticalAlignmentMode = .center
        missileAmmoLabel.text = "50"

        // Low-ammo warning labels
        torpedoWarnLabel = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        torpedoWarnLabel.text = "⚠ LOW AMMO"
        torpedoWarnLabel.fontSize = 13
        torpedoWarnLabel.fontColor = UIColor(red: 1.0, green: 0.65, blue: 0.10, alpha: 1)
        torpedoWarnLabel.horizontalAlignmentMode = .center
        torpedoWarnLabel.verticalAlignmentMode = .center
        torpedoWarnLabel.alpha = 0
        torpedoWarnLabel.name = "torpedoWarnLabel"

        missileWarnLabel = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        missileWarnLabel.text = "⚠ LOW AMMO"
        missileWarnLabel.fontSize = 13
        missileWarnLabel.fontColor = UIColor(red: 1.0, green: 0.65, blue: 0.10, alpha: 1)
        missileWarnLabel.horizontalAlignmentMode = .center
        missileWarnLabel.verticalAlignmentMode = .center
        missileWarnLabel.alpha = 0
        missileWarnLabel.name = "missileWarnLabel"

        // Joystick
        joystick = JoystickNode()

        super.init()

        soundButton.addChild(soundLabel)
        addChild(soundButton)
        pauseButton.addChild(pauseLabel)
        addChild(pauseButton)

        setupLayout()
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    private func setupLayout() {
        // Score panel will be placed by GameScene after scene size is known
        addChild(scoreBg)
        scoreBg.addChild(scoreLabel)
        scoreLabel.position = CGPoint(x: 0, y: 8)
        scoreBg.addChild(livesLabel)
        livesLabel.position = CGPoint(x: 0, y: -12)
        scoreBg.addChild(levelLabel)
        levelLabel.position = CGPoint(x: 0, y: -30)

        // Button labels
        let torpedoIcon = SKSpriteNode(texture: SpriteFactory.torpedo())
        torpedoIcon.name = "torpedoIcon"
        torpedoIcon.size = CGSize(width: btnRadius * 1.25, height: btnRadius * 0.42)
        torpedoButton.addChild(torpedoIcon)
        addChild(torpedoAmmoLabel)

        let missileIcon = SKSpriteNode(texture: SpriteFactory.missile())
        missileIcon.name = "missileIcon"
        missileIcon.size = CGSize(width: btnRadius * 1.15, height: btnRadius * 0.78)
        missileButton.addChild(missileIcon)
        addChild(missileAmmoLabel)

        addChild(torpedoButton)
        addChild(missileButton)
        addChild(torpedoWarnLabel)
        addChild(missileWarnLabel)
        #if os(iOS)
        addChild(joystick)
        #endif
    }

    func layout(sceneSize sz: CGSize, safeAreaInsets insets: UIEdgeInsets = .zero) {
        // ── Ölçekleme: referans yükseklik 768pt (iPad mini landscape)
        // iPhone landscape ~390pt → s ≈ 0.51; iPad 1024pt → s ≈ 1.0
        let s: CGFloat = min(1.0, max(0.5, sz.height / 768.0))

        // Güvenli kenar boşlukları — notch/Dynamic Island/home indicator
        let safeL  = insets.left
        let safeR  = insets.right
        let safeB  = insets.bottom   // home indicator (UIKit bottom → SpriteKit y ofseti)
        let margin: CGFloat = 20

        // Düğmeleri ve joystick'i ölçekle
        torpedoButton.setScale(s)
        missileButton.setScale(s)
        #if os(iOS)
        joystick.setScale(s)
        #endif

        // Ölçeklenmiş buton yarıçapı (pozisyon hesapları için)
        let scaledR = btnRadius * s

        // ── Score panel - sağ üst ──────────────────────────────────────────
        scoreBg.position = CGPoint(x: sz.width - 100 - safeR, y: sz.height - 38)

        // ── Sound + Pause buttons — sol üst ───────────────────────────────
        let topY = sz.height - 22
        soundButton.position = CGPoint(x: 50 + safeL, y: topY)
        pauseButton.position = CGPoint(x: 105 + safeL, y: topY)

        // ── Torpedo button - sağ alt ───────────────────────────────────────
        torpedoButton.position = CGPoint(
            x: sz.width - margin - scaledR - safeR,
            y: margin + scaledR + safeB)
        torpedoAmmoLabel.position = CGPoint(
            x: torpedoButton.position.x,
            y: torpedoButton.position.y + scaledR + 12)

        // ── Missile button - torpil butonunun solunda ──────────────────────
        missileButton.position = CGPoint(
            x: sz.width - margin - scaledR * 3 - safeR,
            y: margin + scaledR + 15 + safeB)
        missileAmmoLabel.position = CGPoint(
            x: missileButton.position.x,
            y: missileButton.position.y + scaledR + 12)

        // ── Low-ammo uyarıları ─────────────────────────────────────────────
        torpedoWarnLabel.position = CGPoint(
            x: torpedoAmmoLabel.position.x,
            y: torpedoAmmoLabel.position.y + 18)
        missileWarnLabel.position = CGPoint(
            x: missileAmmoLabel.position.x,
            y: missileAmmoLabel.position.y + 18)

        // ── Joystick - sol alt (safe area + safeL ile notch'tan uzak) ──────
        #if os(iOS)
        let joyBase: CGFloat = 55 * s
        joystick.position = CGPoint(
            x: margin + joyBase + safeL,
            y: margin + joyBase + safeB)
        #endif
    }

    // MARK: - Score
    func addScore(_ pts: Int) {
        score = max(0, score + pts)
        updateScoreLabel()
        if pts < 0 {
            // Ceza flash kırmızı
            let flash = SKAction.sequence([
                SKAction.colorize(with: .red, colorBlendFactor: 1, duration: 0.05),
                SKAction.colorize(with: UIColor(red: 1.0, green: 0.95, blue: 0.3, alpha: 1), colorBlendFactor: 1, duration: 0.2)
            ])
            scoreLabel.run(flash)
        } else {
            // Puan bounce animasyonu
            let bounce = SKAction.sequence([
                SKAction.scale(to: 1.3, duration: 0.07),
                SKAction.scale(to: 1.0, duration: 0.1)
            ])
            scoreLabel.run(bounce)
        }
    }

    private func updateScoreLabel() {
        scoreLabel.text = String(format: "SCORE: %d", score)
    }

    // MARK: - Lives
    func loseLife() -> Bool {
        lives -= 1
        updateLivesLabel()
        return lives <= 0
    }

    /// Bonus kutusu kaptığında can ekler (max GC.maxLives = 10)
    func gainLife() {
        guard lives < GC.maxLives else { return }
        lives += 1
        updateLivesLabel()
        let pulse = SKAction.sequence([
            SKAction.scale(to: 1.35, duration: 0.10),
            SKAction.scale(to: 1.0,  duration: 0.14)
        ])
        livesLabel.run(pulse)
    }

    /// Easter egg / cheat — sınırsız can ver (maxLives'ı aşar)
    func cheatSetLives(_ n: Int) {
        lives = n
        if n > 99 {
            livesLabel.text = "❤️∞"
        } else {
            updateLivesLabel()
        }
    }

    func updateLivesLabel() {
        // Cheat modunda (99+) tek kalp + sonsuzluk — binlerce emoji oluşturmaktan kaçın
        if lives > 99 {
            livesLabel.text = "❤️∞"
            return
        }
        let hearts = String(repeating: "❤️", count: max(0, lives))
        // Boş yuvalar: başlangıç canlarının altına düştüyse göster
        let emptyCount = max(0, min(GC.startingLives, GC.startingLives - lives))
        let empties = lives < GC.startingLives ? String(repeating: "🖤", count: emptyCount) : ""
        livesLabel.text = hearts + empties
    }

    /// GameScene'e can label'ının sahne koordinatını verir (kalp animasyonu için)
    func livesLabelScenePosition() -> CGPoint {
        CGPoint(x: scoreBg.position.x + livesLabel.position.x,
                y: scoreBg.position.y + livesLabel.position.y)
    }

    func setLevel(_ value: Int) {
        level = value
        levelLabel.text = "LEVEL: \(value)"
    }

    // MARK: - Button press highlight
    func highlightButton(_ btn: SKShapeNode, on: Bool) {
        btn.alpha = on ? 0.95 : 0.75
        btn.setScale(on ? 1.12 : 1.0)
    }

    @discardableResult
    func consumeTorpedoAmmo() -> Bool {
        guard torpedoAmmo > 0 else { return false }
        torpedoAmmo -= 1
        updateAmmoLabels()
        return true
    }

    @discardableResult
    func consumeMissileAmmo() -> Bool {
        guard missileAmmo > 0 else { return false }
        missileAmmo -= 1
        updateAmmoLabels()
        return true
    }

    func hasTorpedoAmmo() -> Bool { torpedoAmmo > 0 }
    func hasMissileAmmo() -> Bool { missileAmmo > 0 }

    func addAmmo(torpedo: Int, missile: Int) {
        torpedoAmmo += torpedo
        missileAmmo += missile
        updateAmmoLabels()
    }

    func setAmmoCounts(torpedo: Int, missile: Int) {
        torpedoAmmo = max(0, torpedo)
        missileAmmo = max(0, missile)
        updateAmmoLabels()
    }

    @discardableResult
    func removeOneTorpedoAmmo() -> Bool {
        guard torpedoAmmo > 0 else { return false }
        torpedoAmmo -= 1
        updateAmmoLabels()
        return true
    }

    @discardableResult
    func removeOneMissileAmmo() -> Bool {
        guard missileAmmo > 0 else { return false }
        missileAmmo -= 1
        updateAmmoLabels()
        return true
    }

    func scorePosition(in node: SKNode) -> CGPoint {
        node.convert(scoreBg.position, from: self)
    }

    func torpedoAmmoPosition(in node: SKNode) -> CGPoint {
        node.convert(torpedoAmmoLabel.position, from: self)
    }

    func missileAmmoPosition(in node: SKNode) -> CGPoint {
        node.convert(missileAmmoLabel.position, from: self)
    }

    func updateSoundButtonLabel() {
        soundLabel.text = SoundManager.shared.soundMode.icon
    }

    func setPauseIcon(isPaused: Bool) {
        pauseLabel.text = isPaused ? "▶" : "⏸"
    }

    private func updateAmmoLabels() {
        torpedoAmmoLabel.text = "\(torpedoAmmo)"
        missileAmmoLabel.text = "\(missileAmmo)"

        torpedoAmmoLabel.fontColor = torpedoAmmo == 0
            ? UIColor(red: 1.0, green: 0.28, blue: 0.28, alpha: 1)
            : UIColor(red: 1.0, green: 0.95, blue: 0.20, alpha: 1.0)
        missileAmmoLabel.fontColor = missileAmmo == 0
            ? UIColor(red: 1.0, green: 0.28, blue: 0.28, alpha: 1)
            : UIColor(red: 1.0, green: 0.95, blue: 0.20, alpha: 1.0)

        torpedoButton.alpha = torpedoAmmo == 0 ? 0.35 : 0.75
        missileButton.alpha = missileAmmo == 0 ? 0.35 : 0.75

        updateLowAmmoWarning(label: torpedoWarnLabel, ammo: torpedoAmmo)
        updateLowAmmoWarning(label: missileWarnLabel, ammo: missileAmmo)
    }

    private func updateLowAmmoWarning(label: SKLabelNode, ammo: Int) {
        let shouldShow = ammo > 0 && ammo <= ammoLowThreshold
        if shouldShow {
            if label.alpha == 0 {
                label.removeAllActions()
                label.alpha = 1
                label.setScale(1)
                label.run(.repeatForever(.sequence([
                    .group([
                        .sequence([.scale(to: 1.15, duration: 0.22), .scale(to: 0.92, duration: 0.18)]),
                        .sequence([.fadeAlpha(to: 0.4, duration: 0.22), .fadeAlpha(to: 1.0, duration: 0.18)])
                    ])
                ])))
            }
        } else {
            label.removeAllActions()
            label.alpha = 0
            label.setScale(1)
        }
    }
}
