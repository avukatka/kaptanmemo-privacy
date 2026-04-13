import SpriteKit

// MARK: - Splash / Logo Scene
// autoStart = false → startLogoAnimation() çağrılana kadar bekler (intro video sonrası)
// autoStart = true  → didMove'da hemen başlar
final class SplashScene: SKScene {

    /// GameViewController tarafından ayarlanır; intro video sonrası false olur.
    var autoStart: Bool = true

    override func didMove(to view: SKView) {
        anchorPoint = CGPoint(x: 0, y: 0)
        backgroundColor = .black
        if autoStart {
            setupLogo()
        }
    }

    /// GameViewController'ın video fade-out tamamlanınca çağırdığı metod.
    func startLogoAnimation() {
        setupLogo()
    }

    // MARK: - Logo Kurulum + Animasyon
    private func setupLogo() {
        let cx = size.width  / 2
        let cy = size.height / 2

        // Siyah arka plan
        let bg = SKSpriteNode(color: .black, size: size)
        bg.position  = CGPoint(x: cx, y: cy)
        bg.zPosition = 0
        addChild(bg)

        // Logo görseli
        let texture = SKTexture(imageNamed: "logo")
        let logo    = SKSpriteNode(texture: texture)

        let imgW = texture.size().width
        let imgH = texture.size().height

        // Landscape ekrana tamamen doldur, taşan kısım maskeyle kesilir
        let scaleH = size.height / imgH
        let scaleW = size.width  / imgW
        let scale  = max(scaleH, scaleW)

        logo.setScale(scale)
        logo.position  = CGPoint(x: cx, y: cy)
        logo.zPosition = 1
        logo.alpha     = 0

        let cropNode = SKCropNode()
        cropNode.zPosition = 1
        let mask = SKSpriteNode(color: .white, size: size)
        mask.position    = CGPoint(x: cx, y: cy)
        cropNode.maskNode = mask
        cropNode.addChild(logo)
        addChild(cropNode)

        // "KAPTAN MEMO" başlığı
        let shadow = SKLabelNode(fontNamed: "Courier-Bold")
        shadow.text      = "CAPTAIN MEMO"
        shadow.fontSize  = 34
        shadow.fontColor = UIColor(red: 0.0, green: 0.15, blue: 0.45, alpha: 0.85)
        shadow.horizontalAlignmentMode = .center
        shadow.verticalAlignmentMode   = .center
        shadow.position  = CGPoint(x: cx + 2, y: 34)
        shadow.zPosition = 2
        shadow.alpha     = 0
        addChild(shadow)

        let title = SKLabelNode(fontNamed: "Courier-Bold")
        title.text      = "CAPTAIN MEMO"
        title.fontSize  = 34
        title.fontColor = UIColor(red: 1.0, green: 0.92, blue: 0.18, alpha: 1)
        title.horizontalAlignmentMode = .center
        title.verticalAlignmentMode   = .center
        title.position  = CGPoint(x: cx, y: 36)
        title.zPosition = 3
        title.alpha     = 0
        addChild(title)

        // Parlama efekti
        let glow = SKAction.sequence([
            SKAction.colorize(with: .white, colorBlendFactor: 0.5, duration: 0.7),
            SKAction.colorize(with: UIColor(red: 1.0, green: 0.92, blue: 0.18, alpha: 1),
                              colorBlendFactor: 1.0, duration: 0.7)
        ])

        // ── Zamanlama ─────────────────────────────────────────────────
        let fadeInDur:  TimeInterval = 1.0   // logo beliriş
        let holdDur:    TimeInterval = 5.0   // 5 saniye ekranda kalır
        let fadeOutDur: TimeInterval = 0.8   // karartma
        let titleDelay: TimeInterval = 0.3   // başlık biraz geç çıksın

        let fadeIn  = SKAction.fadeIn(withDuration: fadeInDur)
        let hold    = SKAction.wait(forDuration: holdDur)
        let fadeOut = SKAction.fadeOut(withDuration: fadeOutDur)

        logo.run(SKAction.sequence([fadeIn, hold, fadeOut]))

        shadow.run(SKAction.sequence([
            SKAction.wait(forDuration: titleDelay),
            fadeIn, hold, fadeOut
        ]))
        title.run(SKAction.sequence([
            SKAction.wait(forDuration: titleDelay),
            fadeIn,
            SKAction.repeatForever(glow)
        ]))
        title.run(SKAction.sequence([
            SKAction.wait(forDuration: titleDelay + fadeInDur + holdDur),
            fadeOut
        ]))

        // MenuScene'e geçiş
        let totalWait = titleDelay + fadeInDur + holdDur + fadeOutDur + 0.1
        run(SKAction.sequence([
            SKAction.wait(forDuration: totalWait),
            SKAction.run { [weak self] in
                guard let self else { return }
                let menu = MenuScene(size: self.size)
                menu.scaleMode = .resizeFill
                self.view?.presentScene(menu, transition: SKTransition.fade(withDuration: 0.5))
            }
        ]))
    }

    // Dokunulunca animasyonu atla
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        removeAllActions()
        children.forEach { $0.removeAllActions() }
        let menu = MenuScene(size: size)
        menu.scaleMode = .resizeFill
        view?.presentScene(menu, transition: SKTransition.fade(withDuration: 0.3))
    }
}
