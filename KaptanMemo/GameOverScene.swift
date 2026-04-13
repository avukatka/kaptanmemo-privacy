import SpriteKit
import UIKit
import StoreKit

// MARK: - Game Over Scene
final class GameOverScene: SKScene {

    private let finalScore: Int
    private weak var hallPanel: SKShapeNode?
    private weak var hallStatusLabel: SKLabelNode?
    private weak var playerRankLabel: SKLabelNode?
    private weak var paywallPanel: SKNode?
    private let rankFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter
    }()

    init(size: CGSize, score: Int) {
        self.finalScore = score
        super.init(size: size)
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    override func didMove(to view: SKView) {
        anchorPoint = CGPoint(x: 0, y: 0)
        HighScoreManager.save(finalScore)
        HapticManager.shared.gameOver()

        setupBackground()
        setupExplosion()
        setupGameOverTitle()
        setupScoreLabels()
        setupHallOfFamePanel()
        setupButtons()
        setupSignature()
        observeHallOfFame()
        GameCenterManager.shared.reportScore(finalScore)
    }

    // MARK: - Arka Plan (gameover_bg.jpg — orijinal Kaptan Memo kapak resmi)
    private func setupBackground() {
        let cx = size.width  / 2
        let cy = size.height / 2

        // texture.size() yüklemeyi zorlar → güvenilir boyut
        let texture = SKTexture(imageNamed: "gameover_bg")
        let texSize = texture.size()

        if texSize.width > 1 {
            let scaleW = size.width  / texSize.width
            let scaleH = size.height / texSize.height
            let scale  = max(scaleW, scaleH)

            let bg = SKSpriteNode(texture: texture,
                                  size: CGSize(width:  texSize.width  * scale,
                                               height: texSize.height * scale))
            bg.position  = CGPoint(x: cx, y: cy)
            bg.zPosition = -10
            addChild(bg)
        } else {
            // Fallback: koyu okyanus
            backgroundColor = UIColor(red: 0.04, green: 0.08, blue: 0.20, alpha: 1)
        }

        // Hafif karartma — yazıların okunması için
        let overlay = SKSpriteNode(color: UIColor(white: 0, alpha: 0.32), size: size)
        overlay.position  = CGPoint(x: cx, y: cy)
        overlay.zPosition = -9
        addChild(overlay)
    }

    // MARK: - Patlama Animasyonu
    private func setupExplosion() {
        let frames = SpriteFactory.explosionFrames()
        let boom   = SKSpriteNode(texture: frames[0])
        boom.size      = CGSize(width: 130, height: 130)
        boom.position  = CGPoint(x: size.width / 2, y: size.height * 0.82)
        boom.zPosition = 5
        addChild(boom)
        boom.run(SKAction.sequence([
            SKAction.animate(with: frames, timePerFrame: 0.07, resize: false, restore: false),
            SKAction.fadeOut(withDuration: 0.2),
            SKAction.removeFromParent()
        ]))
    }

    // MARK: - "Game Over" başlığı
    private func setupGameOverTitle() {
        let cx = size.width / 2

        // Gölge
        let shadow = SKLabelNode(fontNamed: "Courier-Bold")
        shadow.text      = "Game Over"
        shadow.fontSize  = 52
        shadow.fontColor = UIColor(red: 0.3, green: 0.0, blue: 0.0, alpha: 0.85)
        shadow.horizontalAlignmentMode = .center
        shadow.verticalAlignmentMode   = .center
        shadow.position  = CGPoint(x: cx + 3, y: size.height * 0.72 - 3)
        shadow.zPosition = 9
        addChild(shadow)

        let title = SKLabelNode(fontNamed: "Courier-Bold")
        title.text      = "Game Over"
        title.fontSize  = 52
        title.fontColor = UIColor(red: 1.0, green: 0.92, blue: 0.92, alpha: 1)
        title.horizontalAlignmentMode = .center
        title.verticalAlignmentMode   = .center
        title.position  = CGPoint(x: cx, y: size.height * 0.72)
        title.zPosition = 10
        addChild(title)
    }

    // MARK: - Score
    private func setupScoreLabels() {
        let cx   = size.width / 2

        let blink = SKAction.repeatForever(SKAction.sequence([
            SKAction.fadeAlpha(to: 0.25, duration: 0.45),
            SKAction.fadeAlpha(to: 1.00, duration: 0.45)
        ]))

        // Score
        let scoreLbl = SKLabelNode(fontNamed: "Courier-Bold")
        scoreLbl.text      = "Score:  \(finalScore)"
        scoreLbl.fontSize  = 30
        scoreLbl.fontColor = UIColor(red: 1.0, green: 0.92, blue: 0.2, alpha: 1)
        scoreLbl.horizontalAlignmentMode = .center
        scoreLbl.verticalAlignmentMode   = .center
        scoreLbl.position  = CGPoint(x: cx, y: size.height * 0.57)
        scoreLbl.zPosition = 10
        scoreLbl.run(blink)
        addChild(scoreLbl)
    }

    private func setupHallOfFamePanel() {
        let panel = SKShapeNode(rectOf: CGSize(width: min(size.width * 0.76, 560), height: 216), cornerRadius: 18)
        panel.fillColor = UIColor(white: 0.03, alpha: 0.70)
        panel.strokeColor = UIColor(red: 0.96, green: 0.82, blue: 0.18, alpha: 0.90)
        panel.lineWidth = 2.5
        panel.position = CGPoint(x: size.width / 2, y: size.height * 0.36)
        panel.zPosition = 10
        addChild(panel)
        hallPanel = panel

        let title = SKLabelNode(fontNamed: "Courier-Bold")
        title.text = "HALL OF FAME"
        title.fontSize = 22
        title.fontColor = UIColor(red: 1.0, green: 0.90, blue: 0.30, alpha: 1)
        title.position = CGPoint(x: 0, y: 62)
        panel.addChild(title)

        let status = SKLabelNode(fontNamed: "Courier")
        status.text = "Connecting to Game Center..."
        status.fontSize = 13
        status.fontColor = UIColor(white: 0.88, alpha: 0.92)
        status.position = CGPoint(x: 0, y: 38)
        status.name = "hallStatus"
        status.preferredMaxLayoutWidth = panel.frame.width - 36
        status.numberOfLines = 2
        status.verticalAlignmentMode = .center
        panel.addChild(status)
        hallStatusLabel = status

        let rank = SKLabelNode(fontNamed: "Courier-Bold")
        rank.text = "Global rank: --"
        rank.fontSize = 15
        rank.fontColor = UIColor(red: 0.55, green: 0.92, blue: 1.0, alpha: 1)
        rank.position = CGPoint(x: 0, y: -86)
        rank.name = "playerRank"
        panel.addChild(rank)
        playerRankLabel = rank
    }

    private func observeHallOfFame() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleHallOfFameUpdate(_:)),
            name: GameCenterManager.hallOfFameDidUpdate,
            object: nil
        )
        renderHallOfFame(GameCenterManager.shared.latestSnapshot)
    }

    @objc private func handleHallOfFameUpdate(_ notification: Notification) {
        guard let snapshot = notification.object as? HallOfFameSnapshot else { return }
        renderHallOfFame(snapshot)
    }

    private func renderHallOfFame(_ snapshot: HallOfFameSnapshot) {
        hallStatusLabel?.text = snapshot.statusText

        let rankText: String
        if let localRank = snapshot.localRank {
            rankText = "\(snapshot.localPlayerName ?? "Player") ranked \(formattedRank(localRank)) globally"
        } else if snapshot.isAuthenticated {
            rankText = "No global rank yet for this score"
        } else {
            rankText = "Sign in to Game Center for global ranking"
        }
        playerRankLabel?.text = rankText

        hallPanel?.childNode(withName: "hallList")?.removeFromParent()
        let listContainer = SKNode()
        listContainer.name = "hallList"
        hallPanel?.addChild(listContainer)

        if snapshot.entries.isEmpty {
            let placeholder = SKLabelNode(fontNamed: "Courier")
            placeholder.text = snapshot.isAuthenticated ? "Waiting for the first score..." : "Local score saved"
            placeholder.fontSize = 14
            placeholder.fontColor = UIColor(white: 0.86, alpha: 0.9)
            placeholder.position = CGPoint(x: 0, y: 6)
            listContainer.addChild(placeholder)
            return
        }

        for (index, entry) in snapshot.entries.enumerated() {
            let row = SKLabelNode(fontNamed: "Courier")
            row.horizontalAlignmentMode = .left
            row.fontSize = 12
            row.fontColor = index < 3
                ? UIColor(red: 1.0, green: 0.88, blue: 0.36, alpha: 1)
                : UIColor(white: 0.92, alpha: 0.95)

            let column = index < 5 ? -210.0 : 20.0
            let rowIndex = index % 5
            row.position = CGPoint(x: column, y: 20 - CGFloat(rowIndex) * 20)
            let trimmedName = String(entry.name.prefix(10))
            let paddedName = trimmedName.padding(toLength: 10, withPad: " ", startingAt: 0)
            row.text = "\(formattedRank(entry.rank)). \(paddedName) \(formattedScore(entry.score))"
            listContainer.addChild(row)
        }

        if let localRank = snapshot.localRank, localRank > 10 {
            let separator = SKShapeNode(rectOf: CGSize(width: (hallPanel?.frame.width ?? 320) - 42, height: 1.5), cornerRadius: 0.5)
            separator.fillColor = UIColor(red: 1.0, green: 0.84, blue: 0.20, alpha: 0.55)
            separator.strokeColor = .clear
            separator.position = CGPoint(x: 0, y: -45)
            listContainer.addChild(separator)

            let playerRow = SKLabelNode(fontNamed: "Courier-Bold")
            playerRow.horizontalAlignmentMode = .center
            playerRow.fontSize = 13
            playerRow.fontColor = UIColor(red: 0.55, green: 0.92, blue: 1.0, alpha: 1)
            let name = String((snapshot.localPlayerName ?? "Player").prefix(10))
            let score = formattedScore(snapshot.localPlayerScore ?? finalScore)
            playerRow.text = "11. \(formattedRank(localRank))  \(name)  \(score)"
            playerRow.position = CGPoint(x: 0, y: -64)
            listContainer.addChild(playerRow)
        }
    }

    private func formattedRank(_ rank: Int) -> String {
        rankFormatter.string(from: NSNumber(value: rank)) ?? "\(rank)"
    }

    private func formattedScore(_ score: Int) -> String {
        rankFormatter.string(from: NSNumber(value: score)) ?? "\(score)"
    }

    // MARK: - Try Again & Share Butonları
    private func setupButtons() {
        let cx = size.width / 2
        let btnY = size.height * 0.08

        #if os(iOS)
        // iOS: Try Again sola, Share sağa
        makeButton(text: "▶  Try Again",
                   name: "restart",
                   position: CGPoint(x: cx - 128, y: btnY),
                   color: UIColor(red: 0.1, green: 0.50, blue: 0.90, alpha: 0.88),
                   stroke: UIColor(red: 0.4, green: 0.80, blue: 1.00, alpha: 0.9),
                   width: 210, height: 52)

        makeButton(text: "📤  Share",
                   name: "share",
                   position: CGPoint(x: cx + 108, y: btnY),
                   color: UIColor(red: 0.12, green: 0.55, blue: 0.28, alpha: 0.88),
                   stroke: UIColor(red: 0.38, green: 1.0, blue: 0.58, alpha: 0.9),
                   width: 160, height: 52)
        #else
        // tvOS: sadece Try Again, ortada
        makeButton(text: "▶  Try Again",
                   name: "restart",
                   position: CGPoint(x: cx, y: btnY),
                   color: UIColor(red: 0.1, green: 0.50, blue: 0.90, alpha: 0.88),
                   stroke: UIColor(red: 0.4, green: 0.80, blue: 1.00, alpha: 0.9),
                   width: 210, height: 52)
        #endif
    }

    #if os(iOS)
    private func shareScore() {
        HapticManager.shared.tapButton()
        let best = HighScoreManager.get()
        var text = "🚢 I scored \(finalScore) in Captain Memo!"
        if finalScore >= best { text += " That's my all-time best!" }
        text += "\n⚓ Download and beat me! #CaptainMemo"

        let vc = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        vc.completionWithItemsHandler = { _, completed, _, _ in
            guard completed else { return }
            // Paylaşım sonrası bonus — sonraki oyunda +15 torpido +15 füze
            UserDefaults.standard.set(true, forKey: "pendingShareBonus")
        }
        // iPad için popover source
        if let popover = vc.popoverPresentationController,
           let view = view {
            popover.sourceView = view
            popover.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.maxY - 80, width: 0, height: 0)
            popover.permittedArrowDirections = .down
        }
        view?.window?.rootViewController?.present(vc, animated: true)
    }
    #endif

    private func makeButton(text: String, name: String, position: CGPoint,
                             color: UIColor, stroke: UIColor,
                             width: CGFloat, height: CGFloat) {
        let btn = SKShapeNode(rectOf: CGSize(width: width, height: height), cornerRadius: 13)
        btn.fillColor   = color
        btn.strokeColor = stroke
        btn.lineWidth   = 2.5
        btn.name        = name
        btn.position    = position
        btn.zPosition   = 10
        addChild(btn)

        let lbl = SKLabelNode(fontNamed: "Courier-Bold")
        lbl.text     = text
        lbl.fontSize = height * 0.46
        lbl.fontColor = .white
        lbl.verticalAlignmentMode = .center
        lbl.name     = name
        btn.addChild(lbl)
    }

    // MARK: - "By Aytug" imzası — siyah, sağ alt köşe, dikey
    private func setupSignature() {
        let lbl = SKLabelNode(fontNamed: "SnellRoundhand-Bold")
        lbl.text      = "By Aytug"
        lbl.fontSize  = 17
        lbl.fontColor = UIColor(red: 0.0, green: 0.0, blue: 0.0, alpha: 0.80)
        lbl.horizontalAlignmentMode = .left
        lbl.verticalAlignmentMode   = .center
        lbl.position  = CGPoint(x: size.width - 14, y: 8)
        lbl.zRotation = .pi / 2
        lbl.zPosition = 20
        addChild(lbl)
    }

    // MARK: - Touch
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        let loc   = touch.location(in: self)
        let nodes = self.nodes(at: loc)

        // Paywall paneli açıkken buton tıkları
        if paywallPanel != nil {
            if nodes.contains(where: { $0.name == "paywall_buy" }) {
                handlePurchaseTap()
            } else if nodes.contains(where: { $0.name == "paywall_ad" }) {
                handleWatchAdTap()
            } else if nodes.contains(where: { $0.name == "paywall_restore" }) {
                handleRestoreTap()
            } else if nodes.contains(where: { $0.name == "paywall_cancel" }) {
                dismissPaywall()
            }
            return
        }

        if nodes.contains(where: { $0.name == "restart" }) {
            HapticManager.shared.tapButton()
            if IAPManager.shared.hasPurchased {
                // Satın alınmış → direkt başlat
                launchGame()
            } else {
                // Seçim paneli göster
                showPaywallPanel()
            }
        }

        #if os(iOS)
        if nodes.contains(where: { $0.name == "share" }) {
            shareScore()
        }
        #endif
    }

    // MARK: - tvOS Controller (Siri Remote / MFi gamepad)
    #if os(tvOS)
    override func update(_ currentTime: TimeInterval) {
        let gc = GameControllerManager.shared
        if gc.anyActionPressed {
            gc.clearActionPressed()
            guard paywallPanel == nil else { return }
            launchGame()
        }
    }
    #endif

    // MARK: - Direct Game Launch

    private func launchGame() {
        SoundManager.shared.setAudioSuspended(false)
        let scene = GameScene(size: self.size)
        scene.scaleMode = .resizeFill
        self.view?.presentScene(scene, transition: SKTransition.doorway(withDuration: 0.8))
    }

    // MARK: - Paywall Panel

    private func showPaywallPanel() {
        dismissPaywall()   // varsa önce kaldır

        let panelW = min(size.width * 0.88, 520)
        let panelH: CGFloat = 290

        let bg = SKShapeNode(rectOf: CGSize(width: size.width, height: size.height), cornerRadius: 0)
        bg.fillColor   = UIColor(white: 0, alpha: 0.55)
        bg.strokeColor = .clear
        bg.position    = CGPoint(x: size.width / 2, y: size.height / 2)
        bg.zPosition   = 40
        bg.name        = "paywallDimmer"

        let panel = SKShapeNode(rectOf: CGSize(width: panelW, height: panelH), cornerRadius: 20)
        panel.fillColor   = UIColor(red: 0.04, green: 0.09, blue: 0.20, alpha: 0.97)
        panel.strokeColor = UIColor(red: 1.0, green: 0.84, blue: 0.24, alpha: 0.95)
        panel.lineWidth   = 2.5
        panel.position    = CGPoint(x: size.width / 2, y: size.height / 2)
        panel.zPosition   = 41

        // Başlık
        let title = SKLabelNode(fontNamed: "Courier-Bold")
        title.text      = "CONTINUE?"
        title.fontSize  = 24
        title.fontColor = UIColor(red: 1.0, green: 0.92, blue: 0.30, alpha: 1)
        title.verticalAlignmentMode   = .center
        title.horizontalAlignmentMode = .center
        title.position  = CGPoint(x: 0, y: panelH / 2 - 36)
        panel.addChild(title)

        let priceStr = IAPManager.shared.priceString

        // ── Satın Al butonu ─────────────────────────────────────────────
        let buyBtn = makePaywallButton(
            text: "🏴‍☠️  Own the Game — \(priceStr)",
            subtext: "Ad-Free Forever • +2 Lives • +50 Ammo / Level",
            name: "paywall_buy",
            y: 60,
            color: UIColor(red: 0.68, green: 0.49, blue: 0.06, alpha: 0.92),
            stroke: UIColor(red: 1.0, green: 0.84, blue: 0.22, alpha: 1),
            width: panelW - 40
        )
        panel.addChild(buyBtn)

        // ── Reklam İzle butonu ──────────────────────────────────────────
        let adBtn = makePaywallButton(
            text: "📺  Watch Ad & Continue",
            subtext: "Free — watch a short ad each time",
            name: "paywall_ad",
            y: -30,
            color: UIColor(red: 0.08, green: 0.36, blue: 0.72, alpha: 0.92),
            stroke: UIColor(red: 0.38, green: 0.72, blue: 1.0, alpha: 1),
            width: panelW - 40
        )
        panel.addChild(adBtn)

        // ── Restore & Cancel ────────────────────────────────────────────
        let restoreBtn = SKLabelNode(fontNamed: "Courier")
        restoreBtn.text      = "Restore Purchase"
        restoreBtn.fontSize  = 13
        restoreBtn.fontColor = UIColor(white: 0.65, alpha: 0.85)
        restoreBtn.verticalAlignmentMode   = .center
        restoreBtn.horizontalAlignmentMode = .center
        restoreBtn.name      = "paywall_restore"
        restoreBtn.position  = CGPoint(x: -60, y: -panelH / 2 + 26)
        panel.addChild(restoreBtn)

        let cancelBtn = SKLabelNode(fontNamed: "Courier-Bold")
        cancelBtn.text      = "✕  Cancel"
        cancelBtn.fontSize  = 13
        cancelBtn.fontColor = UIColor(white: 0.65, alpha: 0.85)
        cancelBtn.verticalAlignmentMode   = .center
        cancelBtn.horizontalAlignmentMode = .center
        cancelBtn.name      = "paywall_cancel"
        cancelBtn.position  = CGPoint(x: 70, y: -panelH / 2 + 26)
        panel.addChild(cancelBtn)

        let container = SKNode()
        container.name = "paywallContainer"
        container.zPosition = 40
        container.addChild(bg)
        container.addChild(panel)
        addChild(container)
        paywallPanel = container

        // Panel açılış animasyonu
        panel.setScale(0.82)
        panel.alpha = 0
        panel.run(.group([
            .scale(to: 1.0, duration: 0.22),
            .fadeIn(withDuration: 0.20)
        ]))
    }

    private func makePaywallButton(text: String, subtext: String, name: String,
                                    y: CGFloat, color: UIColor, stroke: UIColor,
                                    width: CGFloat) -> SKNode {
        let h: CGFloat = 68
        let btn = SKShapeNode(rectOf: CGSize(width: width, height: h), cornerRadius: 14)
        btn.fillColor   = color
        btn.strokeColor = stroke
        btn.lineWidth   = 2
        btn.name        = name
        btn.position    = CGPoint(x: 0, y: y)

        let mainLbl = SKLabelNode(fontNamed: "Courier-Bold")
        mainLbl.text      = text
        mainLbl.fontSize  = 16
        mainLbl.fontColor = .white
        mainLbl.verticalAlignmentMode   = .center
        mainLbl.horizontalAlignmentMode = .center
        mainLbl.name      = name
        mainLbl.position  = CGPoint(x: 0, y: 10)
        btn.addChild(mainLbl)

        let subLbl = SKLabelNode(fontNamed: "Courier")
        subLbl.text      = subtext
        subLbl.fontSize  = 11
        subLbl.fontColor = UIColor(white: 0.85, alpha: 0.88)
        subLbl.verticalAlignmentMode   = .center
        subLbl.horizontalAlignmentMode = .center
        subLbl.name      = name
        subLbl.position  = CGPoint(x: 0, y: -14)
        btn.addChild(subLbl)

        return btn
    }

    private func dismissPaywall() {
        paywallPanel?.removeFromParent()
        paywallPanel = nil
    }

    // MARK: - IAP Purchase

    private func handlePurchaseTap() {
        HapticManager.shared.tapButton()
        Task { @MainActor in
            do {
                let success = try await IAPManager.shared.purchase()
                if success {
                    dismissPaywall()
                    launchGame()
                }
                // iptal edildiyse panel açık kalır
            } catch {
                showIAPError(error.localizedDescription)
            }
        }
    }

    // MARK: - Restore

    private func handleRestoreTap() {
        HapticManager.shared.tapButton()
        Task { @MainActor in
            let restored = await IAPManager.shared.restorePurchases()
            if restored {
                dismissPaywall()
                launchGame()
            } else {
                showIAPError("No previous purchase found.")
            }
        }
    }

    // MARK: - Watch Ad

    private func handleWatchAdTap() {
        HapticManager.shared.tapButton()
        dismissPaywall()
        let presenter = view?.window?.rootViewController
        AdManager.shared.showRestartInterstitial(from: presenter) { [weak self] in
            self?.launchGame()
        }
    }

    // MARK: - Error Feedback

    private func showIAPError(_ message: String) {
        let lbl = SKLabelNode(fontNamed: "Courier")
        lbl.text      = message
        lbl.fontSize  = 14
        lbl.fontColor = UIColor(red: 1.0, green: 0.4, blue: 0.4, alpha: 1)
        lbl.horizontalAlignmentMode = .center
        lbl.verticalAlignmentMode   = .center
        lbl.position  = CGPoint(x: size.width / 2, y: size.height * 0.14)
        lbl.zPosition = 50
        addChild(lbl)
        lbl.run(.sequence([
            .wait(forDuration: 3.0),
            .fadeOut(withDuration: 0.5),
            .removeFromParent()
        ]))
    }
}
