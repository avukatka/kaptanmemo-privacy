import SpriteKit
import GameplayKit
import UIKit
import StoreKit
import AVFoundation
import GameController

// MARK: - Main Game Scene
final class GameScene: SKScene, SKPhysicsContactDelegate {

    // MARK: - Properties
    private var background:   Background!
    private var player:       Player!
    private var hud:          HUD!

    private var enemies:   [Enemy]    = []
    private var obstacles: [Obstacle] = []
    private var missiles:  [Missile]  = []
    private var bonusBoxes: [BonusBox] = []

    // Bonus kutu kill sayaçları
    private var shipKillCount: Int = 0
    private var planeKillCount: Int = 0
    private var nextShipBoxAt:  Int = Int.random(in: 1...5)
    private var nextPlaneBoxAt: Int = Int.random(in: 1...5)

    // Level başı skor referansı — her level içinde kazanılan puana göre geçiş
    private var levelStartScore: Int = 0

    // Level istatistikleri
    private var levelMissilesFired:  Int = 0
    private var levelMissilesHit:    Int = 0
    private var levelTorpedoesFired: Int = 0
    private var levelTorpedoesHit:   Int = 0
    private var levelEnemiesKilled:  Int = 0
    private var levelEnemyScore:     Int = 0
    private var levelBirdsHit:       Int = 0
    private var levelBirdPenalty:    Int = 0
    private var levelSharksHit:      Int = 0
    private var levelSharkPenalty:   Int = 0

    private var waterY:    CGFloat = 0
    private var skyFloorY: CGFloat = 0

    private var lastTime: TimeInterval = 0

    // MARK: - GameplayKit: State Machine
    private var stateMachine: GKStateMachine!

    // MARK: - GameplayKit: Agent System
    // GKComponentSystem tüm aktif enemy agent'larını tek noktadan günceller
    private let agentSystem = GKComponentSystem(componentClass: GKAgent2D.self)

    // Player agent: enemy'ler bu pozisyona seek yapar
    private let playerAgent = GKAgent2D()

    // MARK: - GameplayKit: Randomization
    // GKShuffledDistribution → her spawn döngüsünde tüm tipler eşit görünür (tekrar yok)
    private lazy var enemyTypeRng     = GKShuffledDistribution(lowestValue: 0,
                                                               highestValue: EnemyKind.allCases.count - 1)
    private lazy var obstacleTypeRng  = GKShuffledDistribution(lowestValue: 0,
                                                               highestValue: ObstacleKind.allCases.count - 1)

    // GKGaussianDistribution → spawn Y pozisyonları orta bölgede yoğunlaşır, doğal dağılım
    private lazy var gaussianY = GKGaussianDistribution(randomSource: GKMersenneTwisterRandomSource(),
                                                        mean: 0, deviation: 35)

    // Spawn timers
    private var enemySpawnTimer:    TimeInterval = 0
    private var obstacleSpawnTimer: TimeInterval = 0
    private var decoFishSpawnTimer: TimeInterval = 0
    private let decoFishInterval:   TimeInterval = 1.8  // ilk bölümler için daha sakin

    // Weapon cooldowns
    private var torpedoCooldown: TimeInterval = 0
    private var missileCooldown: TimeInterval = 0
    private let torpedoInterval: TimeInterval = 0.12
    private let missileInterval: TimeInterval = 0.17

    // Touch tracking
    private var torpedoTouchID: ObjectIdentifier?
    private var missileTouchID: ObjectIdentifier?
    private var isFiringTorpedo = false
    private var isFiringMissile = false
    private var currentLevel = 1
    private var levelTransitionTimer: TimeInterval = 0
    private var levelOverlay: SKNode?

    // MARK: - Boss Sistemi
    private var levelAEnemyIndices:  [Int] = [1]  // level için Na düşman indeksleri
    private var bossSpawnTriggered = false         // bu levelde boss çıktı mı?
    private var activeBosses:        [EnemyBoss] = []  // sahnedeki boss(lar)

    // MARK: - Victory Video
    private var victoryVideoIndex   = 0         // 0→4 sırayla döner (5 video)
    private var pendingVictoryReward = 0
    private var victoryAVPlayer:    AVPlayer?
    private var victoryVideoNode:   SKVideoNode?

    // MARK: - Game End (Level 26 tamamlandı)
    static let maxLevel = 26
    private var gameEndAVPlayer:  AVPlayer?
    private var gameEndVideoNode: SKVideoNode?
    private var gameEndStep = 0   // 0 = random(1-3) oynuyor, 1 = victory4 oynuyor

    // MARK: - Easter Egg Cheat (RRRTTTRRRTT + bekle)
    // Sıra: roket×3 → torpil×3 → roket×3 → torpil×3 sonra ~1.5s tuşsuz bekle
    private enum CheatInput: Equatable { case rocket, torpedo }
    private static let cheatSequence: [CheatInput] = [
        .rocket, .rocket, .rocket,
        .torpedo, .torpedo, .torpedo,
        .rocket, .rocket, .rocket,
        .torpedo, .torpedo, .torpedo
    ]
    private var cheatBuffer: [CheatInput] = []
    private var cheatWaitTimer: TimeInterval = 0   // >0 → bekleme modunda
    private let cheatWaitWindow: TimeInterval = 1.5

    // MARK: - Convenience: oyun aktif mi?
    private var isPlaying: Bool { stateMachine.currentState is PlayingState }
    private var isLevelTransitioning: Bool { levelTransitionTimer > 0 }

    // MARK: - Scene Setup
    override func willMove(from view: SKView) {
        removeVictoryVideoNode()
        NotificationCenter.default.removeObserver(self, name: .AVPlayerItemDidPlayToEndTime, object: nil)
        GameControllerManager.shared.stopListening()
    }

    override func didMove(to view: SKView) {
        anchorPoint = CGPoint(x: 0, y: 0)
        GameControllerManager.shared.startListening()
        physicsWorld.gravity = .zero
        physicsWorld.contactDelegate = self
        SpriteFactory.prewarmEffectTextures()

        // Ekran en/boy oranına göre su yüzeyi ve gökyüzü sınırları dinamik belirlenir.
        // iPad ~1.33:1 → GC sabitleri geçerli. iPhone landscape ~2.0-2.4:1 → daha dar
        // ekranda aynı oynanabilir alanı hissettirmek için oran artırılır.
        let aspect = size.width / size.height
        // t=0: iPad (aspect≈1.33), t=1: en geniş iPhone (aspect≈2.4)
        let t = max(0, min(1, (aspect - 1.33) / (2.40 - 1.33)))
        let adaptedWaterRatio = GC.waterRatio + (0.62 - GC.waterRatio) * t
        let adaptedSkyRatio   = GC.skyRatio   + (0.86 - GC.skyRatio)   * t
        waterY    = size.height * adaptedWaterRatio
        skyFloorY = size.height * adaptedSkyRatio

        setupBackground()
        setupPlayer()
        setupHUD()
        setupStateMachine()
    }

    private func setupBackground() {
        background = Background()
        background.setup(sceneSize: size, waterY: waterY)
        addChild(background)

        let oceanBg = SKSpriteNode(color: UIColor(red: 0.08, green: 0.28, blue: 0.58, alpha: 1),
                                    size: CGSize(width: size.width, height: waterY))
        oceanBg.anchorPoint = CGPoint(x: 0, y: 0)
        oceanBg.position = .zero
        oceanBg.zPosition = ZPos.background - 2
        addChild(oceanBg)

        let skyBg = SKSpriteNode(color: UIColor(red: 0.48, green: 0.76, blue: 0.96, alpha: 1),
                                   size: CGSize(width: size.width, height: size.height - waterY))
        skyBg.anchorPoint = CGPoint(x: 0, y: 0)
        skyBg.position = CGPoint(x: 0, y: waterY)
        skyBg.zPosition = ZPos.background - 2
        addChild(skyBg)
    }

    private func setupPlayer() {
        player = Player.make()
        player.position = CGPoint(x: size.width * 0.2, y: waterY * 0.55)
        player.minX = 40
        player.maxX = size.width - GC.playerSize.width / 2 - 8
        player.minY = 10
        player.maxY = waterY + 15
        addChild(player)

        // Player agent başlangıç pozisyonu
        playerAgent.position = vector_float2(Float(player.position.x), Float(player.position.y))
        playerAgent.maxSpeed = Float(GC.playerSpeed)
        playerAgent.radius = Float(max(GC.playerSize.width, GC.playerSize.height) / 2)
    }

    private func setupHUD() {
        hud = HUD()
        let safeInsets: UIEdgeInsets
        #if os(iOS)
        safeInsets = view?.safeAreaInsets ?? .zero
        #else
        safeInsets = .zero
        #endif
        hud.layout(sceneSize: size, safeAreaInsets: safeInsets)
        hud.setLevel(currentLevel)
        hud.zPosition = ZPos.hud
        addChild(hud)
        HapticManager.shared.prepare()
        applyPendingShareBonus()
        applyPurchaseStartBonus()
    }

    /// Satın alma bonusu — oyun başında +2 can ve +50 mermi
    private func applyPurchaseStartBonus() {
        guard IAPManager.shared.hasPurchased else { return }
        let livesToAdd = min(IAPManager.bonusLivesPerLevel, GC.maxLives - hud.lives)
        for _ in 0..<livesToAdd { hud.gainLife() }
        hud.addAmmo(torpedo: IAPManager.bonusAmmoPerLevel,
                    missile: IAPManager.bonusAmmoPerLevel)
    }

    // Paylaşım bonusu — önceki oyun sonunda share yapıldıysa +15 ammo ver
    private func applyPendingShareBonus() {
        guard UserDefaults.standard.bool(forKey: "pendingShareBonus") else { return }
        UserDefaults.standard.set(false, forKey: "pendingShareBonus")
        hud.addAmmo(torpedo: 15, missile: 15)

        let popup = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        popup.text = "🎁 Share Bonus: +15 Torpedoes & +15 Missiles!"
        popup.fontSize = 16
        popup.fontColor = UIColor(red: 0.38, green: 1.0, blue: 0.58, alpha: 1)
        popup.position = CGPoint(x: size.width / 2, y: size.height * 0.65)
        popup.horizontalAlignmentMode = .center
        popup.zPosition = ZPos.hud + 5
        popup.alpha = 0
        addChild(popup)
        popup.run(.sequence([
            .fadeIn(withDuration: 0.3),
            .wait(forDuration: 2.2),
            .group([.moveBy(x: 0, y: 24, duration: 0.5), .fadeOut(withDuration: 0.5)]),
            .removeFromParent()
        ]))
        HapticManager.shared.bonusCollect()
    }

    private func setupStateMachine() {
        setupLevelEnemyIndices()   // level 1 için indeksleri hazırla
        let playing  = PlayingState(self)
        let paused   = PausedState(self)
        let gameOver = GameOverState(self)
        stateMachine = GKStateMachine(states: [playing, paused, gameOver])
        stateMachine.enter(PlayingState.self)
        SoundManager.shared.setAudioSuspended(false)
        SoundManager.shared.startBackgroundMusic()   // oyun başlarken müzik açılır
    }

    // Boss tetiklemesi için gereken sabit kill sayısı
    private func killsNeededToAdvance(from level: Int) -> Int { GC.bossKillsToTrigger }

    // Level için Na düşman indekslerini hazırla
    private func setupLevelEnemyIndices() {
        bossSpawnTriggered = false
        if currentLevel <= 17 {
            levelAEnemyIndices = [currentLevel]
        } else {
            // 18. levelden itibaren rastgele 2 farklı indeks (1–17)
            var pool = Array(1...17)
            pool.shuffle()
            levelAEnemyIndices = Array(pool.prefix(2))
        }
    }

    private func ammoReward(forNextLevel level: Int) -> Int {
        switch level {
        case 2: return 50
        case 3: return 75
        case 4: return 100
        case 5: return 150
        default: return 150 + (level - 5) * 50
        }
    }

    private func difficultyMultiplier() -> CGFloat {
        1.0 + CGFloat(currentLevel - 1) * 0.14
    }

    private func currentEnemySpawnInterval() -> TimeInterval {
        max(1.05, GC.enemySpawn - Double(currentLevel - 1) * 0.18)
    }

    private func currentObstacleSpawnInterval() -> TimeInterval {
        max(2.10, GC.obstacleSpawn - Double(currentLevel - 1) * 0.15)
    }

    /// Her level için düşman havuzu — solo → ikili → üçlü → dörtlü kombinasyonlar
    private func allowedEnemyKinds() -> [EnemyKind] {
        switch currentLevel {
        // ── Solo bölümler (her karakter ayrı ayrı tanıtılır) ──────────────
        case 1:  return [.enemySub]
        case 2:  return [.airplane]
        case 3:  return [.airplane1]
        case 4:  return [.airplane2]
        case 5:  return [.airplane3]
        case 6:  return [.ship]
        // ── İkili: 1 deniz + 1 hava ───────────────────────────────────────
        case 7:  return [.enemySub, .airplane]
        case 8:  return [.enemySub, .airplane1]
        case 9:  return [.ship,     .airplane2]
        case 10: return [.ship,     .airplane3]
        case 11: return [.enemySub, .airplane2]
        case 12: return [.ship,     .airplane1]
        case 13: return [.enemySub, .airplane3]
        case 14: return [.ship,     .airplane]
        // ── Üçlü kombinasyonlar ───────────────────────────────────────────
        case 15: return [.enemySub, .ship, .airplane]
        case 16: return [.enemySub, .airplane, .airplane1]
        case 17: return [.ship,     .airplane2, .airplane3]
        case 18: return [.enemySub, .ship,  .airplane2]
        case 19: return [.ship,     .airplane1, .airplane3]
        case 20: return [.enemySub, .airplane2, .airplane3]
        // ── Dörtlü + (tüm karakterler, artan yoğunluk) ───────────────────
        default: return [.enemySub, .ship, .airplane, .airplane1, .airplane2, .airplane3]
        }
    }

    private func allowedObstacleKinds() -> [ObstacleKind] {
        switch currentLevel {
        case 1, 2:
            return [.flamingo, .flamingoRight]
        case 3:
            return [.seagull, .flamingo, .flamingoRight]
        case 4:
            return [.sharkLeft, .sharkRight, .seagull, .flamingo, .flamingoRight]
        default:
            return ObstacleKind.allCases
        }
    }

    private func nextLevelIfNeeded() {
        guard !isLevelTransitioning else { return }
        guard !bossSpawnTriggered   else { return }
        guard levelEnemiesKilled >= GC.bossKillsToTrigger else { return }
        spawnBoss()
    }

    // MARK: - Boss Spawn
    private func spawnBoss() {
        bossSpawnTriggered = true
        clearActiveThreats()          // normal düşmanları temizle

        for (i, idx) in levelAEnemyIndices.enumerated() {
            let boss = EnemyBoss.make(levelIndex: idx,
                                      sceneWidth: size.width,
                                      sceneHeight: size.height,
                                      waterY: waterY)
            // Başlangıç Y pozisyonu türüne göre
            let startY: CGFloat
            switch boss.bossType {
            case .ship:      startY = waterY + GC.bossSize.height * 0.32
            case .airplane:  startY = (waterY + 60 + size.height - 30) / 2
            case .submarine: startY = max(GC.enemySubMinY + 20, waterY * 0.50)
            }
            boss.position   = CGPoint(x: size.width + 80 + CGFloat(i) * 260, y: startY)
            boss.onDropBomb = { [weak self] pos in self?.spawnBossBomb(from: pos) }
            addChild(boss)
            activeBosses.append(boss)
        }
        showBossWarning()
    }

    private func spawnBossBomb(from bossPos: CGPoint) {
        guard isPlaying else { return }
        let bomb = BossBomb.make(at: bossPos, toward: player.position)
        addChild(bomb)
        SoundManager.shared.playDepthCharge()
    }

    private func showBossWarning() {
        let lbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        lbl.text      = "⚠️  BOSS !"
        lbl.fontSize  = min(size.width * 0.062, 42)
        lbl.fontColor = UIColor(red: 1.0, green: 0.22, blue: 0.22, alpha: 1)
        lbl.position  = CGPoint(x: size.width / 2, y: size.height * 0.52)
        lbl.horizontalAlignmentMode = .center
        lbl.zPosition = ZPos.hud + 10
        lbl.alpha = 0
        addChild(lbl)
        lbl.run(.sequence([
            .fadeIn(withDuration: 0.20),
            .group([.scale(to: 1.22, duration: 0.14), .wait(forDuration: 0.14)]),
            .scale(to: 1.0, duration: 0.10),
            .wait(forDuration: 1.6),
            .fadeOut(withDuration: 0.40),
            .removeFromParent()
        ]))
        SoundManager.shared.playClap()
    }

    // MARK: - Boss Hit / Destroy
    func hitBoss(_ boss: EnemyBoss, with projectile: SKNode, at point: CGPoint) {
        guard boss.parent != nil else { return }
        if projectile is Torpedo  { levelTorpedoesHit += 1 }
        if projectile is Missile  { levelMissilesHit  += 1 }
        stopSoundForPlayerProjectile(projectile)
        projectile.removeFromParent()
        missiles.removeAll { $0 === projectile }

        boss.hitPoints -= 1
        boss.updateHPBar()

        // Kırmızı flash
        boss.run(.sequence([
            .colorize(with: .red, colorBlendFactor: 0.88, duration: 0.07),
            .colorize(withColorBlendFactor: 0.0, duration: 0.18)
        ]))
        showExplosion(at: point, isPenalty: false, size: 55)
        HapticManager.shared.explosion()
        SoundManager.shared.playChip()

        // HP popup
        let hpLbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        hpLbl.text      = boss.hitPoints > 0 ? "HP \(boss.hitPoints)" : "💥"
        hpLbl.fontSize  = 20
        hpLbl.fontColor = UIColor(red: 1.0, green: 0.35, blue: 0.35, alpha: 1)
        hpLbl.position  = CGPoint(x: boss.position.x,
                                  y: boss.position.y + boss.size.height / 2 + 16)
        hpLbl.zPosition = ZPos.hud + 5
        hpLbl.alpha = 0
        addChild(hpLbl)
        hpLbl.run(.sequence([
            .fadeIn(withDuration: 0.10),
            .group([.moveBy(x: 0, y: 22, duration: 0.55), .wait(forDuration: 0.55)]),
            .fadeOut(withDuration: 0.28),
            .removeFromParent()
        ]))

        if boss.hitPoints <= 0 { destroyBoss(boss, at: point) }
    }

    private func destroyBoss(_ boss: EnemyBoss, at point: CGPoint) {
        guard boss.parent != nil else { return }
        activeBosses.removeAll { $0 === boss }
        boss.removeFromParent()
        showExplosion(at: point, isPenalty: false, size: 130)
        SoundManager.shared.playChip()
        HapticManager.shared.explosion()

        // Tüm bosslar öldüyse level geç
        if activeBosses.isEmpty {
            let bossScore = 500 * currentLevel
            hud.addScore(bossScore)
            levelEnemiesKilled += 1
            levelEnemyScore    += bossScore
            clearActiveThreats()

            if currentLevel >= GameScene.maxLevel {
                // Oyun bitti — özel bitiş sekansı
                beginGameEndSequence()
            } else {
                currentLevel += 1
                let reward = ammoReward(forNextLevel: currentLevel)
                beginLevelTransition(reward: reward)
            }
        }
    }

    private func clearActiveThreats() {
        for enemy in enemies {
            if let plane = enemy as? EnemyAirplane { agentSystem.removeComponent(plane.agent) }
            if let sub = enemy as? EnemySubmarine { agentSystem.removeComponent(sub.agent) }
            enemy.removeFromParent()
        }
        enemies.removeAll()

        for boss in activeBosses { boss.removeFromParent() }
        activeBosses.removeAll()

        for obstacle in obstacles { obstacle.removeFromParent() }
        obstacles.removeAll()

        for box in bonusBoxes { box.removeFromParent() }
        bonusBoxes.removeAll()

        enumerateChildNodes(withName: "depthCharge") { node, _ in node.removeFromParent() }
        enumerateChildNodes(withName: "enemyTorpedo") { node, _ in node.removeFromParent() }
        enumerateChildNodes(withName: "bossBomb")     { node, _ in node.removeFromParent() }
    }

    private func beginLevelTransition(reward: Int) {
        levelTransitionTimer = 999
        SoundManager.shared.playClap()
        SoundManager.shared.playBonusBeat()
        SoundManager.shared.stopBackgroundMusic()   // müzik victory + level-complete boyunca sustursun
        showVictoryVideo(reward: reward)
    }

    // MARK: - Victory Video Overlay
    private func victoryVideoURL() -> URL? {
        // victory.mov / victory2.mov / victory3.mov / victory4.mp4 / victory5.mp4
        let names = ["victory", "victory2", "victory3", "victory4", "victory5"]
        let name  = names[victoryVideoIndex % names.count]
        return Bundle.main.url(forResource: name, withExtension: "mov")
            ?? Bundle.main.url(forResource: name, withExtension: "mp4")
    }

    private func showVictoryVideo(reward: Int) {
        pendingVictoryReward = reward

        guard let url = victoryVideoURL() else {
            showLevelEndStats(reward: reward)
            return
        }
        victoryVideoIndex = (victoryVideoIndex + 1) % 5

        // ── AVPlayer + SKVideoNode (SpriteKit içinde oynar) ───────────────
        let player = AVPlayer(url: url)
        player.isMuted = false
        self.victoryAVPlayer = player

        let videoNode = SKVideoNode(avPlayer: player)
        videoNode.size      = size
        videoNode.position  = CGPoint(x: size.width / 2, y: size.height / 2)
        videoNode.zPosition = ZPos.hud + 5   // stats (hud+20) bunun üstünde gelir
        videoNode.alpha     = 0
        videoNode.name      = "victoryVideoNode"
        addChild(videoNode)
        self.victoryVideoNode = videoNode

        videoNode.run(.fadeIn(withDuration: 0.30))
        player.play()

        // İstatistikler video oynarken hemen gösterilir (zPosition: hud+20 — videonun üstünde)
        showLevelEndStats(reward: reward)

        // ── Video bitiş: son kareyi dondur, otomatik ilerle ───────────────
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(victoryVideoDidEnd),
            name: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem
        )

        // ── Güvenlik timeout: maks 15 sn ──────────────────────────────────
        run(.sequence([
            .wait(forDuration: 15),
            .run { [weak self] in self?.onVictoryVideoEnded() }
        ]), withKey: "victoryTimeout")
    }

    @objc private func victoryVideoDidEnd() {
        onVictoryVideoEnded()
    }

    private func onVictoryVideoEnded() {
        removeAction(forKey: "victoryTimeout")
        NotificationCenter.default.removeObserver(
            self, name: .AVPlayerItemDidPlayToEndTime, object: nil)
        victoryAVPlayer?.pause()          // son kareyi dondur — node sahnede kalır
        // Video bitti: overlay hâlâ duruyorsa otomatik ilerle
        if childNode(withName: "levelEndOverlay") != nil {
            levelOverlay?.removeFromParent()
            levelOverlay = nil
            runAmmoBonusSequence(reward: ammoReward(forNextLevel: currentLevel))
        }
        // Overlay yoksa kullanıcı zaten ilerledi, bonus sequence çalışıyor
    }

    /// Level geçişi tamamen bitince video node'u temizle
    private func removeVictoryVideoNode() {
        victoryVideoNode?.removeFromParent()
        victoryVideoNode = nil
        victoryAVPlayer  = nil
    }

    // MARK: - Game End Sequence (Level 26 tamamlandı)

    private func beginGameEndSequence() {
        levelTransitionTimer = 999   // oyun güncelleme döngüsünü durdur
        SoundManager.shared.stopBackgroundMusic()
        SoundManager.shared.playClap()
        gameEndStep = 0
        // victory1 / victory2 / victory3 arasından rastgele biri
        let randomIndex = Int.random(in: 1...3)
        playGameEndVideo(named: "gameend\(randomIndex)", nextStep: 1)
    }

    private func playGameEndVideo(named name: String, nextStep: Int) {
        // Önceki video node'u temizle
        gameEndVideoNode?.removeFromParent()
        gameEndAVPlayer?.pause()

        guard let url = Bundle.main.url(forResource: name, withExtension: "mp4") else {
            // Dosya bulunamadıysa bir sonraki adıma geç
            handleGameEndNextStep(nextStep)
            return
        }

        let player = AVPlayer(url: url)
        player.isMuted = false
        gameEndAVPlayer = player

        let videoNode = SKVideoNode(avPlayer: player)
        videoNode.size      = size
        videoNode.position  = CGPoint(x: size.width / 2, y: size.height / 2)
        videoNode.zPosition = ZPos.hud + 30
        videoNode.alpha     = 0
        videoNode.name      = "gameEndVideoNode"
        addChild(videoNode)
        gameEndVideoNode = videoNode

        videoNode.run(.fadeIn(withDuration: 0.4))
        player.play()
        gameEndStep = nextStep

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(gameEndVideoDidFinish),
            name: .AVPlayerItemDidPlayToEndTime,
            object: player.currentItem
        )

        // Güvenlik timeout: maks 30 sn
        let timeout: TimeInterval = 30
        run(.sequence([
            .wait(forDuration: timeout),
            .run { [weak self] in self?.onGameEndVideoTimeout() }
        ]), withKey: "gameEndTimeout")
    }

    @objc private func gameEndVideoDidFinish() {
        NotificationCenter.default.removeObserver(
            self, name: .AVPlayerItemDidPlayToEndTime, object: nil)
        removeAction(forKey: "gameEndTimeout")
        handleGameEndNextStep(gameEndStep)
    }

    private func onGameEndVideoTimeout() {
        NotificationCenter.default.removeObserver(
            self, name: .AVPlayerItemDidPlayToEndTime, object: nil)
        handleGameEndNextStep(gameEndStep)
    }

    private func handleGameEndNextStep(_ step: Int) {
        switch step {
        case 1:
            // Random video bitti → victory4'ü oynat
            playGameEndVideo(named: "gameend4", nextStep: 2)
        default:
            // Her şey bitti → ana menüye dön
            gameEndVideoNode?.removeFromParent()
            gameEndVideoNode = nil
            gameEndAVPlayer?.pause()
            gameEndAVPlayer = nil
            returnToMainMenu()
        }
    }

    private func returnToMainMenu() {
        let sz = size
        view?.presentScene(
            { let m = MenuScene(size: sz); m.scaleMode = .resizeFill; return m }(),
            transition: SKTransition.fade(withDuration: 0.8)
        )
    }

    // MARK: - Easter Egg (Cheat Code)

    private func recordCheatInput(_ input: CheatInput) {
        // Bekleme modundaysa herhangi bir tuş iptal eder
        if cheatWaitTimer > 0 {
            cheatWaitTimer = 0
            cheatBuffer.removeAll()
            return
        }

        cheatBuffer.append(input)

        // Tampon aşırı uzarsa sadece son 12 girişi tut
        let needed = GameScene.cheatSequence.count
        if cheatBuffer.count > needed {
            cheatBuffer.removeFirst(cheatBuffer.count - needed)
        }

        // Sekans tamamlandı mı?
        if cheatBuffer == GameScene.cheatSequence {
            cheatBuffer.removeAll()
            cheatWaitTimer = cheatWaitWindow   // şimdi kullanıcı beklesin
        }
    }

    private func triggerEasterEgg() {
        // ── Bonus ver ──────────────────────────────────────────────────────
        hud.cheatSetLives(1000)
        hud.setAmmoCounts(torpedo: 1000, missile: 1000)

        // ── UIKit overlay (SKTexture yerine — daha güvenilir resim yükleme) ─
        guard let skView = self.view else { return }

        // Önceki easter egg view varsa kaldır
        skView.viewWithTag(9191)?.removeFromSuperview()

        // Resmi bundle'dan yükle (paradox.jpeg)
        let paradoxImage = UIImage(named: "paradox")
            ?? UIImage(contentsOfFile: Bundle.main.path(forResource: "paradox", ofType: "jpeg") ?? "")
            ?? UIImage(contentsOfFile: Bundle.main.path(forResource: "paradox", ofType: "jpg") ?? "")

        // Ana container
        let container = UIView(frame: skView.bounds)
        container.tag             = 9191
        container.backgroundColor = UIColor(white: 0, alpha: 0.78)
        container.alpha           = 0
        skView.addSubview(container)

        // ── Beyaz flash ────────────────────────────────────────────────────
        let flash = UIView(frame: skView.bounds)
        flash.backgroundColor = .white
        flash.alpha           = 0
        skView.addSubview(flash)
        UIView.animate(withDuration: 0.08, animations: {
            flash.alpha = 0.88
        }) { _ in
            UIView.animate(withDuration: 0.22) {
                flash.alpha = 0
            } completion: { _ in
                flash.removeFromSuperview()
            }
        }

        // ── paradox.jpg ────────────────────────────────────────────────────
        if let img = paradoxImage {
            let imgView = UIImageView(image: img)
            imgView.contentMode   = .scaleAspectFit
            imgView.clipsToBounds = true
            let imgW = min(skView.bounds.width * 0.92, 680)
            let imgH = img.size.height > 0
                ? imgW * (img.size.height / img.size.width)
                : imgW * 0.6
            imgView.frame = CGRect(
                x: (skView.bounds.width  - imgW) / 2,
                y: (skView.bounds.height - imgH) / 2 - 30,
                width:  imgW,
                height: imgH
            )
            container.addSubview(imgView)
        }

        // ── Altın metin ────────────────────────────────────────────────────
        let goldColor = UIColor(red: 1.0, green: 0.84, blue: 0.18, alpha: 1)

        let line1 = UILabel()
        line1.text          = "1989  KAAN AYTUĞ"
        line1.textColor     = goldColor
        line1.font          = UIFont.boldSystemFont(ofSize: 22)
        line1.textAlignment = .center
        line1.layer.shadowColor   = UIColor.black.cgColor
        line1.layer.shadowOpacity = 0.9
        line1.layer.shadowRadius  = 4
        line1.layer.shadowOffset  = .zero
        line1.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(line1)

        let line2 = UILabel()
        line2.text          = "Sleepless nights"
        line2.textColor     = goldColor
        line2.font          = UIFont.italicSystemFont(ofSize: 19)
        line2.textAlignment = .center
        line2.layer.shadowColor   = UIColor.black.cgColor
        line2.layer.shadowOpacity = 0.9
        line2.layer.shadowRadius  = 4
        line2.layer.shadowOffset  = .zero
        line2.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(line2)

        NSLayoutConstraint.activate([
            line2.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            line2.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -32),
            line1.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            line1.bottomAnchor.constraint(equalTo: line2.topAnchor, constant: -10)
        ])

        // ── Fade in → 5 sn bekle → 3 sn fade out → kaldır ────────────────
        UIView.animate(withDuration: 0.35) {
            container.alpha = 1
        } completion: { _ in
            // Pulsing animasyonu yazılar için
            UIView.animate(withDuration: 0.9, delay: 0,
                           options: [.repeat, .autoreverse, .allowUserInteraction]) {
                line1.alpha = 0.55
                line2.alpha = 0.55
            }
            // 5 sn sonra fade out
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                UIView.animate(withDuration: 3.0) {
                    container.alpha = 0
                } completion: { _ in
                    container.removeFromSuperview()
                }
            }
        }
    }

    private func showLevelEndStats(reward: Int) {
        let panelW = min(size.width * 0.92, 600)
        let panelH = min(size.height * 0.96, 720)
        let cx     = size.width  / 2
        let cy     = size.height / 2
        let barW   = panelW * 0.44
        let iconX  = cx - panelW * 0.37
        let textX  = cx - panelW * 0.24
        let barCX  = cx + panelW * 0.04
        let pctX   = cx + panelW * 0.31

        let overlay = SKNode()
        overlay.zPosition = ZPos.hud + 20
        overlay.name = "levelEndOverlay"
        addChild(overlay)
        levelOverlay?.removeFromParent()
        levelOverlay = overlay

        // Panel — video üstünde okunabilsin diye hafif şeffaf koyu arka plan
        let panel = SKShapeNode(rectOf: CGSize(width: panelW, height: panelH), cornerRadius: 24)
        panel.fillColor   = UIColor(red: 0.02, green: 0.04, blue: 0.12, alpha: 0.86)
        panel.strokeColor = UIColor(red: 0.95, green: 0.82, blue: 0.25, alpha: 1.0)
        panel.lineWidth   = 3.5
        panel.position    = CGPoint(x: cx, y: cy)
        overlay.addChild(panel)

        // Title — büyük, animasyonlu giriş
        let titleLbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        titleLbl.text      = "LEVEL \(currentLevel - 1)  COMPLETE  🎉"
        titleLbl.fontSize  = min(panelW * 0.173, 63)
        titleLbl.fontColor = UIColor(red: 1.0, green: 0.93, blue: 0.28, alpha: 1)
        titleLbl.position  = CGPoint(x: cx, y: cy + panelH * 0.43)
        overlay.addChild(titleLbl)
        titleLbl.setScale(0.4)
        titleLbl.run(.sequence([
            .group([.scale(to: 1.08, duration: 0.22), .fadeIn(withDuration: 0.18)]),
            .scale(to: 1.0, duration: 0.10)
        ]))

        var rowY = cy + panelH * 0.32

        // ── Helper: section header ────────────────────────────────────────
        func sectionHeader(_ text: String, color: UIColor) {
            let lbl = SKLabelNode(fontNamed: "Courier-Bold")
            lbl.text = text; lbl.fontSize = min(panelW * 0.075, 24)
            lbl.fontColor = color; lbl.position = CGPoint(x: cx, y: rowY)
            overlay.addChild(lbl); rowY -= 42
        }

        // ── Helper: separator line ────────────────────────────────────────
        func separator() {
            let s = SKSpriteNode(color: UIColor(white: 1.0, alpha: 0.10),
                                 size: CGSize(width: panelW * 0.84, height: 1))
            s.position = CGPoint(x: cx, y: rowY); overlay.addChild(s); rowY -= 27
        }

        // ── Helper: animated progress bar ────────────────────────────────
        func progressBar(fraction f: CGFloat, delay d: Double, color c: UIColor) {
            let bg = SKSpriteNode(color: UIColor(white: 0.18, alpha: 0.9),
                                  size: CGSize(width: barW, height: 9))
            bg.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            bg.position    = CGPoint(x: barCX, y: rowY + 6)
            overlay.addChild(bg)

            let fill = SKSpriteNode(color: c, size: CGSize(width: max(4, barW * f), height: 7))
            fill.anchorPoint = CGPoint(x: 0, y: 0.5)
            fill.position    = CGPoint(x: barCX - barW / 2, y: rowY + 6)
            fill.xScale      = 0
            overlay.addChild(fill)
            fill.run(.sequence([.wait(forDuration: d), .scaleX(to: 1.0, duration: 0.40)]))
        }

        // ─── ACCURACY ─────────────────────────────────────────────────────
        sectionHeader("⬥  ACCURACY", color: UIColor(red: 0.75, green: 0.90, blue: 1.0, alpha: 0.9))

        // Missile row
        let misIcon = SKSpriteNode(texture: SpriteFactory.missile(),
                                   size: CGSize(width: 44, height: 15))
        misIcon.position = CGPoint(x: iconX, y: rowY + 6); overlay.addChild(misIcon)

        let mPctVal = levelMissilesFired > 0 ? CGFloat(levelMissilesHit) / CGFloat(levelMissilesFired) : 0
        let mColor  = mPctVal > 0.6 ? UIColor(red: 0.28, green: 1.0, blue: 0.50, alpha: 1)
                    : mPctVal > 0.3 ? UIColor(red: 1.0, green: 0.85, blue: 0.20, alpha: 1)
                    : UIColor(red: 1.0, green: 0.38, blue: 0.38, alpha: 1)
        let mHitLbl = SKLabelNode(fontNamed: "Courier-Bold")
        mHitLbl.text = "\(levelMissilesHit) / \(levelMissilesFired)"
        mHitLbl.fontSize = min(panelW * 0.057, 20)
        mHitLbl.fontColor = UIColor(red: 0.82, green: 0.94, blue: 1.0, alpha: 0.9)
        mHitLbl.horizontalAlignmentMode = .left
        mHitLbl.position = CGPoint(x: textX, y: rowY - 1); overlay.addChild(mHitLbl)
        progressBar(fraction: mPctVal, delay: 0.20, color: mColor)
        let mPctLbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        mPctLbl.text = "\(Int(mPctVal * 100))%"; mPctLbl.fontSize = min(panelW * 0.078, 27)
        mPctLbl.fontColor = mColor; mPctLbl.horizontalAlignmentMode = .right
        mPctLbl.position = CGPoint(x: pctX, y: rowY - 4); mPctLbl.alpha = 0
        overlay.addChild(mPctLbl)
        mPctLbl.run(.sequence([.wait(forDuration: 0.55), .fadeIn(withDuration: 0.18),
                               .scale(to: 1.15, duration: 0.10), .scale(to: 1.0, duration: 0.10)]))
        rowY -= 45

        // Torpedo row
        let torIcon = SKSpriteNode(texture: SpriteFactory.torpedo(),
                                   size: CGSize(width: 44, height: 15))
        torIcon.position = CGPoint(x: iconX, y: rowY + 6); overlay.addChild(torIcon)

        let tPctVal = levelTorpedoesFired > 0 ? CGFloat(levelTorpedoesHit) / CGFloat(levelTorpedoesFired) : 0
        let tColor  = tPctVal > 0.6 ? UIColor(red: 0.28, green: 1.0, blue: 0.50, alpha: 1)
                    : tPctVal > 0.3 ? UIColor(red: 1.0, green: 0.85, blue: 0.20, alpha: 1)
                    : UIColor(red: 1.0, green: 0.38, blue: 0.38, alpha: 1)
        let tHitLbl = SKLabelNode(fontNamed: "Courier-Bold")
        tHitLbl.text = "\(levelTorpedoesHit) / \(levelTorpedoesFired)"
        tHitLbl.fontSize = min(panelW * 0.057, 20)
        tHitLbl.fontColor = UIColor(red: 0.82, green: 0.94, blue: 1.0, alpha: 0.9)
        tHitLbl.horizontalAlignmentMode = .left
        tHitLbl.position = CGPoint(x: textX, y: rowY - 1); overlay.addChild(tHitLbl)
        progressBar(fraction: tPctVal, delay: 0.30, color: tColor)
        let tPctLbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        tPctLbl.text = "\(Int(tPctVal * 100))%"; tPctLbl.fontSize = min(panelW * 0.078, 27)
        tPctLbl.fontColor = tColor; tPctLbl.horizontalAlignmentMode = .right
        tPctLbl.position = CGPoint(x: pctX, y: rowY - 4); tPctLbl.alpha = 0
        overlay.addChild(tPctLbl)
        tPctLbl.run(.sequence([.wait(forDuration: 0.65), .fadeIn(withDuration: 0.18),
                               .scale(to: 1.15, duration: 0.10), .scale(to: 1.0, duration: 0.10)]))
        rowY -= 39

        separator()

        // ─── ENEMIES KILLED ───────────────────────────────────────────────
        if levelEnemiesKilled > 0 {
            sectionHeader("⬥  SCORE", color: UIColor(red: 0.55, green: 1.0, blue: 0.65, alpha: 1))

            // Level düşman görselini göster
            if let repIdx = levelAEnemyIndices.first {
                let enTex = SpriteFactory.levelEnemyTexture(index: repIdx)
                let enSz  = CGSize(width: 60, height: 28)
                let enSprite = SKSpriteNode(texture: enTex, size: enSz)
                enSprite.position = CGPoint(x: iconX, y: rowY + 6)
                enSprite.alpha = 0; overlay.addChild(enSprite)
                enSprite.run(.sequence([.wait(forDuration: 0.45), .fadeIn(withDuration: 0.15),
                                        .scale(to: 1.12, duration: 0.08), .scale(to: 1.0, duration: 0.10)]))
            }

            let killLbl = SKLabelNode(fontNamed: "Courier-Bold")
            killLbl.text = "× \(levelEnemiesKilled)"
            killLbl.fontSize = min(panelW * 0.069, 24)
            killLbl.fontColor = UIColor(red: 0.55, green: 1.0, blue: 0.65, alpha: 1)
            killLbl.horizontalAlignmentMode = .left
            killLbl.position = CGPoint(x: textX, y: rowY - 2); killLbl.alpha = 0
            overlay.addChild(killLbl)
            killLbl.run(.sequence([.wait(forDuration: 0.50), .fadeIn(withDuration: 0.15)]))

            let scoreLbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
            scoreLbl.text = "+\(levelEnemyScore)"
            scoreLbl.fontSize = min(panelW * 0.093, 33)
            scoreLbl.fontColor = UIColor(red: 0.38, green: 1.0, blue: 0.58, alpha: 1)
            scoreLbl.horizontalAlignmentMode = .right
            scoreLbl.position = CGPoint(x: pctX, y: rowY - 6); scoreLbl.alpha = 0
            overlay.addChild(scoreLbl)
            scoreLbl.run(.sequence([.wait(forDuration: 0.55), .fadeIn(withDuration: 0.18),
                                    .scale(to: 1.20, duration: 0.12), .scale(to: 1.0, duration: 0.12)]))
            rowY -= 45
        }

        // ─── PENALTIES ────────────────────────────────────────────────────
        if levelBirdsHit > 0 || levelSharksHit > 0 {
            separator()
            sectionHeader("⬥  PENALTY", color: UIColor(red: 1.0, green: 0.72, blue: 0.28, alpha: 0.95))

            if levelBirdsHit > 0 {
                let bTex = SpriteFactory.seagullFrames().first ?? SpriteFactory.sharkLeft()
                let bSprite = SKSpriteNode(texture: bTex, size: CGSize(width: 38, height: 26))
                bSprite.position = CGPoint(x: iconX, y: rowY + 5)
                bSprite.alpha = 0; overlay.addChild(bSprite)
                bSprite.run(.sequence([.wait(forDuration: 0.50), .fadeIn(withDuration: 0.15)]))

                let bCnt = SKLabelNode(fontNamed: "Courier-Bold")
                bCnt.text = "× \(levelBirdsHit)"
                bCnt.fontSize = min(panelW * 0.060, 21)
                bCnt.fontColor = UIColor(red: 1.0, green: 0.65, blue: 0.35, alpha: 1)
                bCnt.horizontalAlignmentMode = .left
                bCnt.position = CGPoint(x: textX, y: rowY - 2); bCnt.alpha = 0; overlay.addChild(bCnt)
                bCnt.run(.sequence([.wait(forDuration: 0.52), .fadeIn(withDuration: 0.15)]))

                let bPen = SKLabelNode(fontNamed: "MarkerFelt-Wide")
                bPen.text = "-\(levelBirdPenalty)"
                bPen.fontSize = min(panelW * 0.078, 27)
                bPen.fontColor = UIColor(red: 1.0, green: 0.42, blue: 0.28, alpha: 1)
                bPen.horizontalAlignmentMode = .right
                bPen.position = CGPoint(x: pctX, y: rowY - 5); bPen.alpha = 0; overlay.addChild(bPen)
                bPen.run(.sequence([.wait(forDuration: 0.58), .fadeIn(withDuration: 0.15)]))
                rowY -= 39
            }

            if levelSharksHit > 0 {
                let sSprite = SKSpriteNode(texture: SpriteFactory.sharkLeft(),
                                           size: CGSize(width: 50, height: 26))
                sSprite.position = CGPoint(x: iconX, y: rowY + 5)
                sSprite.alpha = 0; overlay.addChild(sSprite)
                sSprite.run(.sequence([.wait(forDuration: 0.55), .fadeIn(withDuration: 0.15)]))

                let sCnt = SKLabelNode(fontNamed: "Courier-Bold")
                sCnt.text = "× \(levelSharksHit)"
                sCnt.fontSize = min(panelW * 0.060, 21)
                sCnt.fontColor = UIColor(red: 1.0, green: 0.45, blue: 0.45, alpha: 1)
                sCnt.horizontalAlignmentMode = .left
                sCnt.position = CGPoint(x: textX, y: rowY - 2); sCnt.alpha = 0; overlay.addChild(sCnt)
                sCnt.run(.sequence([.wait(forDuration: 0.57), .fadeIn(withDuration: 0.15)]))

                let sPen = SKLabelNode(fontNamed: "MarkerFelt-Wide")
                sPen.text = "-\(levelSharkPenalty)"
                sPen.fontSize = min(panelW * 0.078, 27)
                sPen.fontColor = UIColor(red: 1.0, green: 0.30, blue: 0.30, alpha: 1)
                sPen.horizontalAlignmentMode = .right
                sPen.position = CGPoint(x: pctX, y: rowY - 5); sPen.alpha = 0; overlay.addChild(sPen)
                sPen.run(.sequence([.wait(forDuration: 0.62), .fadeIn(withDuration: 0.15)]))
                rowY -= 39
            }
        }

        // ─── AMMO BONUS ───────────────────────────────────────────────────
        separator()
        sectionHeader("⬥  BONUS", color: UIColor(red: 1.0, green: 0.88, blue: 0.24, alpha: 1))

        let remainAmmo = hud.missileAmmo + hud.torpedoAmmo
        let ammoBonus  = remainAmmo * 5
        let bLbl = SKLabelNode(fontNamed: "Courier-Bold")
        bLbl.text = "\(remainAmmo)  ×  5"
        bLbl.fontSize = min(panelW * 0.063, 21)
        bLbl.fontColor = UIColor(red: 1.0, green: 0.88, blue: 0.24, alpha: 1)
        bLbl.horizontalAlignmentMode = .left
        bLbl.position = CGPoint(x: iconX, y: rowY - 2); overlay.addChild(bLbl)

        let bScore = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        bScore.text = "+\(ammoBonus)"; bScore.fontSize = min(panelW * 0.098, 35)
        bScore.fontColor = UIColor(red: 1.0, green: 0.93, blue: 0.28, alpha: 1)
        bScore.horizontalAlignmentMode = .right
        bScore.position = CGPoint(x: pctX, y: rowY - 6); bScore.alpha = 0; overlay.addChild(bScore)
        bScore.run(.sequence([.wait(forDuration: 0.68), .fadeIn(withDuration: 0.20),
                              .scale(to: 1.22, duration: 0.12), .scale(to: 1.0, duration: 0.12)]))

        // ─── TAP TO CONTINUE ──────────────────────────────────────────────
        let tapHint = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        tapHint.text      = "▶  NEXT"
        tapHint.fontSize  = min(panelW * 0.090, 32)
        tapHint.fontColor = UIColor(red: 1.0, green: 0.93, blue: 0.28, alpha: 1)
        tapHint.position  = CGPoint(x: cx, y: cy - panelH * 0.46)
        tapHint.name      = "levelEndTap"
        overlay.addChild(tapHint)
        tapHint.run(SKAction.repeatForever(SKAction.sequence([
            SKAction.fadeAlpha(to: 0.22, duration: 0.65),
            SKAction.fadeAlpha(to: 1.00, duration: 0.65)
        ])))

        // Pop-in
        overlay.setScale(0.78)
        overlay.run(SKAction.sequence([
            SKAction.group([.fadeIn(withDuration: 0.22), .scale(to: 1.0, duration: 0.26)])
        ]))
        addTransitionSparkles(to: overlay, around: panel.position)
    }

    private func runAmmoBonusSequence(reward: Int) {
        let missileCount = hud.missileAmmo
        let torpedoCount = hud.torpedoAmmo
        let totalBonus = (missileCount + torpedoCount) * 5

        if totalBonus == 0 {
            finishLevelTransition(reward: reward)
            return
        }

        let steps = max(6, min(18, max(missileCount, torpedoCount)))
        let missileStart = hud.missileAmmoPosition(in: self)
        let torpedoStart = hud.torpedoAmmoPosition(in: self)
        let bonusStart = CGPoint(x: (missileStart.x + torpedoStart.x) / 2, y: max(missileStart.y, torpedoStart.y) + 16)

        var actions: [SKAction] = []
        for step in 1...steps {
            actions.append(.run { [weak self] in
                guard let self else { return }
                let remainingMissiles = max(0, Int(round(Double(missileCount) * Double(steps - step) / Double(steps))))
                let remainingTorpedoes = max(0, Int(round(Double(torpedoCount) * Double(steps - step) / Double(steps))))
                self.hud.setAmmoCounts(torpedo: remainingTorpedoes, missile: remainingMissiles)
            })
            actions.append(.wait(forDuration: 0.03))
        }

        actions.append(.run { [weak self] in
            self?.hud.setAmmoCounts(torpedo: 0, missile: 0)
            self?.animateCombinedAmmoBonus(totalBonus: totalBonus, from: bonusStart)
        })
        actions.append(.wait(forDuration: 0.7))
        actions.append(.run { [weak self] in self?.finishLevelTransition(reward: reward) })
        run(.sequence(actions), withKey: "levelTransitionSequence")
    }

    private func animateCombinedAmmoBonus(totalBonus: Int, from startPoint: CGPoint) {
        let scorePoint = hud.scorePosition(in: self)
        hud.addScore(totalBonus)

        let burst = SKShapeNode(circleOfRadius: 18)
        burst.fillColor = UIColor(red: 1.0, green: 0.88, blue: 0.24, alpha: 0.22)
        burst.strokeColor = UIColor(red: 0.62, green: 0.94, blue: 1.0, alpha: 0.95)
        burst.lineWidth = 3
        burst.position = startPoint
        burst.zPosition = ZPos.hud + 28
        addChild(burst)

        let label = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        label.text = "BONUS +\(totalBonus)"
        label.fontSize = 24
        label.fontColor = UIColor(red: 1.0, green: 0.93, blue: 0.38, alpha: 1)
        label.position = startPoint
        label.zPosition = ZPos.hud + 30
        addChild(label)

        let subtitle = SKLabelNode(fontNamed: "Courier-Bold")
        subtitle.text = "MISSILE + TORPEDO X5"
        subtitle.fontSize = 15
        subtitle.fontColor = UIColor(red: 0.58, green: 0.92, blue: 1.0, alpha: 0.96)
        subtitle.position = CGPoint(x: startPoint.x, y: startPoint.y - 22)
        subtitle.zPosition = ZPos.hud + 30
        addChild(subtitle)

        let flyTarget = CGPoint(x: scorePoint.x, y: scorePoint.y + 8)
        let group = SKAction.group([
            .move(to: flyTarget, duration: 0.54),
            .fadeOut(withDuration: 0.54),
            .sequence([.scale(to: 1.24, duration: 0.14), .scale(to: 0.94, duration: 0.40)])
        ])

        burst.run(.sequence([
            .group([
                .scale(to: 2.4, duration: 0.26),
                .fadeOut(withDuration: 0.26)
            ]),
            .removeFromParent()
        ]))
        label.run(.sequence([group, .removeFromParent()]))
        subtitle.run(.sequence([group, .removeFromParent()]))

        levelOverlay?.run(.sequence([
            .scale(to: 1.025, duration: 0.08),
            .scale(to: 1.0, duration: 0.12)
        ]))
    }

    private func finishLevelTransition(reward: Int) {
        hud.setLevel(currentLevel)
        // Satın alma varsa her level'a +50 ammo ve +2 can ekle
        let extraAmmo = IAPManager.shared.hasPurchased ? IAPManager.bonusAmmoPerLevel : 0
        hud.addAmmo(torpedo: reward + extraAmmo, missile: reward + extraAmmo)
        if IAPManager.shared.hasPurchased {
            let livesToAdd = min(IAPManager.bonusLivesPerLevel, GC.maxLives - hud.lives)
            for _ in 0..<livesToAdd { hud.gainLife() }
        }
        levelStartScore = hud.score
        SoundManager.shared.playLevelUp()
        HapticManager.shared.levelUp()
        flashToNextLevel()
        removeVictoryVideoNode()          // dondurulmuş video artık kalkmış olsun
        levelTransitionTimer = 1.6        // level intro kalktı — daha kısa bekleme
        resetLevelStats()
        setupLevelEnemyIndices()          // yeni level için Na indekslerini ayarla

        if currentLevel == 4 { requestReviewIfAppropriate() }
    }

    private func resetLevelStats() {
        levelMissilesFired = 0; levelMissilesHit = 0
        levelTorpedoesFired = 0; levelTorpedoesHit = 0
        levelEnemiesKilled = 0; levelEnemyScore = 0
        levelBirdsHit = 0; levelBirdPenalty = 0
        levelSharksHit = 0; levelSharkPenalty = 0
        bossSpawnTriggered = false
        activeBosses.removeAll()
    }

    private func flashToNextLevel() {
        if let overlay = levelOverlay {
            let pulse = SKAction.sequence([
                .group([
                    .scale(to: 1.06, duration: 0.14),
                    .fadeAlpha(to: 0.95, duration: 0.10)
                ]),
                .group([
                    .scale(to: 1.0, duration: 0.26),
                    .fadeOut(withDuration: 0.36)
                ]),
                .removeFromParent()
            ])
            overlay.run(pulse)
        }

        let warmFlash = SKSpriteNode(color: UIColor(red: 1.0, green: 0.94, blue: 0.58, alpha: 1),
                                     size: size)
        warmFlash.position = CGPoint(x: size.width / 2, y: size.height / 2)
        warmFlash.zPosition = ZPos.hud + 39
        warmFlash.alpha = 0
        addChild(warmFlash)

        let flash = SKSpriteNode(color: UIColor(red: 1.0, green: 0.97, blue: 0.82, alpha: 1),
                                 size: size)
        flash.position = CGPoint(x: size.width / 2, y: size.height / 2)
        flash.zPosition = ZPos.hud + 40
        flash.alpha = 0
        addChild(flash)

        let gleam = SKShapeNode(circleOfRadius: max(size.width, size.height) * 0.11)
        gleam.fillColor = UIColor.white.withAlphaComponent(0.30)
        gleam.strokeColor = UIColor(red: 1.0, green: 0.96, blue: 0.65, alpha: 0.9)
        gleam.lineWidth = 4
        gleam.position = CGPoint(x: size.width / 2, y: size.height / 2)
        gleam.zPosition = ZPos.hud + 41
        gleam.alpha = 0
        addChild(gleam)

        warmFlash.run(.sequence([
            .fadeAlpha(to: 0.55, duration: 0.08),
            .fadeAlpha(to: 0.0, duration: 0.42),
            .removeFromParent()
        ]))
        flash.run(.sequence([
            .fadeAlpha(to: 0.92, duration: 0.10),
            .fadeAlpha(to: 0.0, duration: 0.45),
            .removeFromParent()
        ]))
        gleam.run(.sequence([
            .group([
                .fadeAlpha(to: 1.0, duration: 0.06),
                .scale(to: 1.9, duration: 0.28)
            ]),
            .group([
                .fadeOut(withDuration: 0.22),
                .scale(to: 2.35, duration: 0.22)
            ]),
            .removeFromParent()
        ]))
    }

    private func showLevelIntroAnnouncement() {
        let panelW  = min(size.width * 0.92, 600)
        let panelH  = min(size.height * 0.86, 480)
        let cx      = size.width  / 2
        let cy      = size.height / 2
        let iconCol = cx - panelW * 0.36        // sprite X position (left column)
        let lblCol  = cx + panelW * 0.10        // score label X position (right column)

        let container = SKNode()
        container.zPosition = ZPos.hud + 50
        container.alpha = 0
        container.name  = "levelIntroContainer"
        addChild(container)

        // ── Panel ──────────────────────────────────────────────────────────
        let panel = SKShapeNode(rectOf: CGSize(width: panelW, height: panelH), cornerRadius: 24)
        panel.fillColor   = UIColor(red: 0.02, green: 0.06, blue: 0.15, alpha: 0.96)
        panel.strokeColor = UIColor(red: 0.95, green: 0.82, blue: 0.25, alpha: 1.0)
        panel.lineWidth   = 3.5
        panel.position    = CGPoint(x: cx, y: cy)
        container.addChild(panel)

        // ── LEVEL title ────────────────────────────────────────────────────
        let titleLbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        titleLbl.text      = "LEVEL  \(currentLevel)"
        titleLbl.fontSize  = min(panelW * 0.115, 42)
        titleLbl.fontColor = UIColor(red: 1.0, green: 0.93, blue: 0.28, alpha: 1)
        titleLbl.position  = CGPoint(x: cx, y: cy + panelH * 0.42)
        container.addChild(titleLbl)
        titleLbl.setScale(0.5)
        titleLbl.run(.group([.scale(to: 1.0, duration: 0.22)]))

        var rowY = cy + panelH * 0.28

        // ── ENEMIES header ─────────────────────────────────────────────────
        let enHdr = SKLabelNode(fontNamed: "Courier-Bold")
        enHdr.text = "⬥  ENEMIES"
        enHdr.fontSize = min(panelW * 0.042, 14)
        enHdr.fontColor = UIColor(red: 0.75, green: 0.90, blue: 1.0, alpha: 0.9)
        enHdr.position = CGPoint(x: cx, y: rowY); container.addChild(enHdr)
        rowY -= 28

        // ── Enemy sprite cards (level-based: Na görselleri) ────────────────
        let indices = levelAEnemyIndices
        let cardW = min(panelW * 0.85 / CGFloat(max(1, indices.count)), 130)
        let startX = cx - cardW * CGFloat(indices.count - 1) / 2

        for (i, idx) in indices.enumerated() {
            let cardX = startX + cardW * CGFloat(i)
            let delay = 0.20 + Double(i) * 0.12
            let tex   = SpriteFactory.levelEnemyTexture(index: idx)
            let sz    = CGSize(width: 72, height: 36)

            let sprite = SKSpriteNode(texture: tex, size: sz)
            sprite.position = CGPoint(x: cardX, y: rowY + 18)
            sprite.alpha = 0; container.addChild(sprite)
            sprite.run(.sequence([
                .wait(forDuration: delay),
                .group([.fadeIn(withDuration: 0.14),
                        .sequence([.scale(to: 1.30, duration: 0.10), .scale(to: 1.0, duration: 0.12)])])
            ]))

            let ptsLbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
            ptsLbl.text = "+\(GC.shipPoints)"
            ptsLbl.fontSize = min(panelW * 0.050, 17)
            ptsLbl.fontColor = UIColor(red: 0.38, green: 1.0, blue: 0.58, alpha: 1)
            ptsLbl.position = CGPoint(x: cardX, y: rowY - 6)
            ptsLbl.alpha = 0; container.addChild(ptsLbl)
            ptsLbl.run(.sequence([
                .wait(forDuration: delay + 0.14),
                .group([.fadeIn(withDuration: 0.12),
                        .sequence([.moveBy(x: 0, y: 5, duration: 0.18), .moveBy(x: 0, y: -5, duration: 0.18)])])
            ]))
        }
        rowY -= 54

        // ── Separator ──────────────────────────────────────────────────────
        let sep1 = SKSpriteNode(color: UIColor(white: 1.0, alpha: 0.10),
                                size: CGSize(width: panelW * 0.84, height: 1))
        sep1.position = CGPoint(x: cx, y: rowY); container.addChild(sep1)
        rowY -= 22

        // ── AVOID header ───────────────────────────────────────────────────
        let avoidHdr = SKLabelNode(fontNamed: "Courier-Bold")
        avoidHdr.text = "⬥  AVOID"
        avoidHdr.fontSize = min(panelW * 0.042, 14)
        avoidHdr.fontColor = UIColor(red: 1.0, green: 0.72, blue: 0.28, alpha: 0.95)
        avoidHdr.position = CGPoint(x: cx, y: rowY); container.addChild(avoidHdr)
        rowY -= 28

        // ── Obstacle cards ─────────────────────────────────────────────────
        let allowed = allowedObstacleKinds()
        var avoidItems: [(SKTexture, CGSize, Int)] = []
        if allowed.contains(.sharkLeft) || allowed.contains(.sharkRight) {
            avoidItems.append((SpriteFactory.sharkLeft(), CGSize(width: 56, height: 28), GC.sharkPenalty))
        }
        if allowed.contains(.seagull) {
            let t = SpriteFactory.seagullFrames().first ?? SKTexture(imageNamed: "seagull")
            avoidItems.append((t, CGSize(width: 38, height: 26), GC.seagullPenalty))
        }
        if allowed.contains(.flamingo) || allowed.contains(.flamingoRight) {
            let t = SpriteFactory.flamingoFrames().first ?? SKTexture(imageNamed: "filamingo1")
            avoidItems.append((t, CGSize(width: 58, height: 30), GC.flamingoPenalty))
        }

        if avoidItems.isEmpty {
            let none = SKLabelNode(fontNamed: "Courier-Bold")
            none.text = "— none —"; none.fontSize = 12
            none.fontColor = UIColor(white: 0.5, alpha: 0.7)
            none.position = CGPoint(x: cx, y: rowY); container.addChild(none)
        } else {
            let avoidCardW = min(panelW * 0.85 / CGFloat(max(1, avoidItems.count)), 130)
            let avoidStartX = cx - avoidCardW * CGFloat(avoidItems.count - 1) / 2
            for (i, (tex, sz, pen)) in avoidItems.enumerated() {
                let ax    = avoidStartX + avoidCardW * CGFloat(i)
                let delay = 0.40 + Double(i) * 0.10
                let s = SKSpriteNode(texture: tex, size: sz)
                s.position = CGPoint(x: ax, y: rowY + 16); s.alpha = 0; container.addChild(s)
                s.run(.sequence([.wait(forDuration: delay), .fadeIn(withDuration: 0.15)]))
                let p = SKLabelNode(fontNamed: "MarkerFelt-Wide")
                p.text = "\(pen)"; p.fontSize = min(panelW * 0.046, 15)
                p.fontColor = UIColor(red: 1.0, green: 0.35, blue: 0.35, alpha: 1)
                p.position = CGPoint(x: ax, y: rowY - 6); p.alpha = 0; container.addChild(p)
                p.run(.sequence([.wait(forDuration: delay + 0.12), .fadeIn(withDuration: 0.14)]))
            }
        }
        rowY -= 52

        // ── Separator ──────────────────────────────────────────────────────
        let sep2 = SKSpriteNode(color: UIColor(white: 1.0, alpha: 0.10),
                                size: CGSize(width: panelW * 0.84, height: 1))
        sep2.position = CGPoint(x: cx, y: rowY); container.addChild(sep2)
        rowY -= 20

        // ── Ammo reward + TARGET kills ─────────────────────────────────────
        let nextReward = ammoReward(forNextLevel: currentLevel + 1)
        let targetScore = killsNeededToAdvance(from: currentLevel)

        // Missile icon + count
        let misIcon = SKSpriteNode(texture: SpriteFactory.missile(),
                                   size: CGSize(width: 44, height: 15))
        misIcon.position = CGPoint(x: cx - panelW * 0.32, y: rowY + 4); container.addChild(misIcon)
        let misLbl = SKLabelNode(fontNamed: "Courier-Bold")
        misLbl.text = "× \(nextReward)"; misLbl.fontSize = 14
        misLbl.fontColor = UIColor(red: 0.55, green: 1.0, blue: 0.65, alpha: 1)
        misLbl.horizontalAlignmentMode = .left
        misLbl.position = CGPoint(x: cx - panelW * 0.22, y: rowY - 3); container.addChild(misLbl)

        // Torpedo icon + count
        let torIcon = SKSpriteNode(texture: SpriteFactory.torpedo(),
                                   size: CGSize(width: 44, height: 15))
        torIcon.position = CGPoint(x: cx - panelW * 0.02, y: rowY + 4); container.addChild(torIcon)
        let torLbl = SKLabelNode(fontNamed: "Courier-Bold")
        torLbl.text = "× \(nextReward)"; torLbl.fontSize = 14
        torLbl.fontColor = UIColor(red: 0.55, green: 1.0, blue: 0.65, alpha: 1)
        torLbl.horizontalAlignmentMode = .left
        torLbl.position = CGPoint(x: cx + panelW * 0.08, y: rowY - 3); container.addChild(torLbl)

        // TARGET label
        let tgtLbl = SKLabelNode(fontNamed: "Courier-Bold")
        tgtLbl.text = "KILL \(targetScore) → BOSS"
        tgtLbl.fontSize = min(panelW * 0.042, 14)
        tgtLbl.fontColor = UIColor(red: 0.55, green: 1.0, blue: 0.65, alpha: 1)
        tgtLbl.horizontalAlignmentMode = .right
        tgtLbl.position = CGPoint(x: cx + panelW * 0.42, y: rowY - 3); container.addChild(tgtLbl)

        // ── ▶ NEXT blink ───────────────────────────────────────────────────
        let tapHint = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        tapHint.text      = "▶  NEXT"
        tapHint.fontSize  = min(panelW * 0.060, 21)
        tapHint.fontColor = UIColor(red: 1.0, green: 0.93, blue: 0.28, alpha: 1)
        tapHint.position  = CGPoint(x: cx, y: cy - panelH * 0.46)
        tapHint.name      = "levelIntroTap"
        container.addChild(tapHint)
        tapHint.run(SKAction.repeatForever(SKAction.sequence([
            SKAction.fadeAlpha(to: 0.22, duration: 0.60),
            SKAction.fadeAlpha(to: 1.00, duration: 0.60)
        ])))

        // ── Pop-in ─────────────────────────────────────────────────────────
        container.setScale(0.78)
        container.run(SKAction.sequence([
            SKAction.group([.fadeIn(withDuration: 0.20), .scale(to: 1.0, duration: 0.24)])
        ]))

        // Auto-dismiss fallback (7 sn)
        container.run(SKAction.sequence([
            SKAction.wait(forDuration: 7.0),
            SKAction.group([.fadeOut(withDuration: 0.28), .scale(to: 0.88, duration: 0.28)]),
            SKAction.removeFromParent()
        ]), withKey: "levelIntroDismiss")

        levelOverlay = container
    }

    private func addTransitionSparkles(to overlay: SKNode, around center: CGPoint) {
        let sparkleColors: [UIColor] = [
            UIColor(red: 1.0, green: 0.92, blue: 0.32, alpha: 1),
            UIColor(red: 1.0, green: 0.52, blue: 0.20, alpha: 1),
            UIColor(red: 0.56, green: 0.90, blue: 1.0, alpha: 1)
        ]

        for index in 0..<8 {
            let sparkle = SKShapeNode(path: sparklePath(radius: CGFloat.random(in: 8...14)))
            sparkle.fillColor = sparkleColors[index % sparkleColors.count].withAlphaComponent(0.28)
            sparkle.strokeColor = sparkleColors[index % sparkleColors.count]
            sparkle.lineWidth = 2
            sparkle.position = CGPoint(
                x: center.x + CGFloat.random(in: -170...170),
                y: center.y + CGFloat.random(in: -62...62)
            )
            sparkle.zPosition = ZPos.hud + 25
            sparkle.alpha = 0.22
            overlay.addChild(sparkle)

            let delay = Double(index) * 0.05
            sparkle.run(.repeatForever(.sequence([
                .wait(forDuration: delay),
                .group([
                    .fadeAlpha(to: 0.95, duration: 0.18),
                    .scale(to: 1.22, duration: 0.18)
                ]),
                .group([
                    .fadeAlpha(to: 0.20, duration: 0.28),
                    .scale(to: 0.92, duration: 0.28)
                ])
            ])))
        }
    }

    private func sparklePath(radius: CGFloat) -> CGPath {
        let path = UIBezierPath()
        let points = 8
        for index in 0..<(points * 2) {
            let angle = CGFloat(index) * .pi / CGFloat(points)
            let pointRadius = index.isMultiple(of: 2) ? radius : radius * 0.42
            let point = CGPoint(x: cos(angle) * pointRadius, y: sin(angle) * pointRadius)
            if index == 0 {
                path.move(to: point)
            } else {
                path.addLine(to: point)
            }
        }
        path.close()
        return path.cgPath
    }

    // MARK: - Update Loop
    override func update(_ currentTime: TimeInterval) {
        guard isPlaying else { return }

        let dt = lastTime == 0 ? 0 : min(currentTime - lastTime, 0.05)
        lastTime = currentTime
        let cgDt = CGFloat(dt)

        // 1. Background
        background.update(deltaTime: dt)

        if isLevelTransitioning {
            // Controller ile level sonu overlay'ini geç
            let gc = GameControllerManager.shared
            if gc.anyActionPressed {
                gc.clearActionPressed()
                if childNode(withName: "levelEndOverlay") != nil {
                    levelOverlay?.removeFromParent()
                    levelOverlay = nil
                    runAmmoBonusSequence(reward: ammoReward(forNextLevel: currentLevel))
                    return
                }
            }

            levelTransitionTimer -= dt
            if levelTransitionTimer <= 0 {
                levelTransitionTimer = 0
                levelOverlay?.removeFromParent()
                levelOverlay = nil
                SoundManager.shared.startBackgroundMusic()  // oyun yeniden başlayınca müziği aç
            }
            return
        }

        // Cheat bekleme sayacı
        if cheatWaitTimer > 0 {
            cheatWaitTimer -= dt
            if cheatWaitTimer <= 0 {
                cheatWaitTimer = 0
                triggerEasterEgg()
            }
        }

        // 2. Player movement — dokunmatik joystick VEYA fiziksel controller
        let gc = GameControllerManager.shared
        let gcDir = gc.moveDirection
        let moveDir: CGVector
        if gcDir.dx != 0 || gcDir.dy != 0 {
            moveDir = gcDir                          // controller öncelikli
        } else if hud.joystick.isActive {
            moveDir = hud.joystick.direction
        } else {
            moveDir = .zero
        }
        if moveDir.dx != 0 || moveDir.dy != 0 {
            player.move(direction: moveDir, deltaTime: cgDt)
        }
        player.update(deltaTime: dt)

        // 3. Player agent pozisyonu güncelle (enemy'ler bunu seek eder)
        playerAgent.position = vector_float2(Float(player.position.x), Float(player.position.y))

        // 4. Tüm GKAgent2D'leri tek seferde güncelle (GKComponentSystem)
        agentSystem.update(deltaTime: dt)

        // 5. Silah cooldown + sürekli ateş (dokunmatik VEYA controller)
        torpedoCooldown -= dt
        missileCooldown -= dt
        if (isFiringTorpedo || gc.isFiringTorpedo) && torpedoCooldown <= 0 {
            fireTorpedo(); torpedoCooldown = torpedoInterval
        }
        if (isFiringMissile || gc.isFiringMissile) && missileCooldown <= 0 {
            fireMissile(); missileCooldown = missileInterval
        }

        // 6. Controller pause butonu
        if gc.pauseRequested {
            gc.clearPauseRequest()
            togglePause()
        }

        // 6. Spawn
        enemySpawnTimer    += dt
        obstacleSpawnTimer += dt
        decoFishSpawnTimer += dt
        if enemySpawnTimer    >= currentEnemySpawnInterval()    { enemySpawnTimer = 0;    spawnEnemy() }
        if obstacleSpawnTimer >= currentObstacleSpawnInterval() { obstacleSpawnTimer = 0; spawnObstacle() }
        if decoFishSpawnTimer >= decoFishInterval { decoFishSpawnTimer = 0; spawnDecoFish() }

        // 7. Enemy fire logic (EnemyShip sadece update'i override eder, diğerleri GKAgent ile gider)
        for enemy in enemies { enemy.update(deltaTime: dt, playerPos: player.position) }
        cleanupOffscreen(&enemies)

        // 7b. Boss güncelle (activeBosses ayrı takip — cleanupOffscreen'e girmiyor)
        for boss in activeBosses { boss.update(deltaTime: dt, playerPos: player.position) }

        // 8. Obstacles
        for obstacle in obstacles { obstacle.update(deltaTime: dt) }
        cleanupOffscreen(&obstacles)
        for obstacle in obstacles where obstacle.kind == .sharkLeft || obstacle.kind == .sharkRight {
            scareDecoFish(near: obstacle.position)
        }

        enumerateChildNodes(withName: "depthCharge") { [weak self] node, _ in
            guard let self else { return }
            if node.position.y <= 4 {
                node.removeFromParent()
                self.showExplosion(at: CGPoint(x: node.position.x, y: 8), isPenalty: true, size: 48)
            }
        }

        // 9. Missile eğrisel yörünge
        for missile in missiles { missile.updateTrajectory(deltaTime: cgDt) }
        missiles = missiles.filter { m in
            if m.position.x > size.width + 100 || m.position.y > size.height + 100 || m.parent == nil {
                m.removeFromParent(); return false
            }
            return true
        }

        // 10. Bonus kutu düşme — yere değerse kaybol
        bonusBoxes = bonusBoxes.filter { box in
            if box.parent == nil { return false }
            if box.update(deltaTime: dt) {
                // Yere değdi — kaybolma animasyonu
                box.physicsBody = nil  // fizik temasını devre dışı bırak
                box.run(.sequence([
                    .group([.scale(to: 0.1, duration: 0.14), .fadeOut(withDuration: 0.14)]),
                    .removeFromParent()
                ]))
                return false
            }
            return true
        }
    }

    // MARK: - Cleanup
    private func cleanupOffscreen<T: SKSpriteNode>(_ array: inout [T]) {
        array = array.filter { node in
            let offLeft  = node.position.x < -200
            let offRight = node.position.x > size.width + 200
            let movesRight = node is SharkLeft || node is FlamingoRight
            let isOffscreen = movesRight ? offRight : offLeft
            if isOffscreen || node.parent == nil {
                if let airplane = node as? EnemyAirplane { agentSystem.removeComponent(airplane.agent) }
                if let sub      = node as? EnemySubmarine { agentSystem.removeComponent(sub.agent) }
                node.removeFromParent()
                return false
            }
            return true
        }
    }

    // MARK: - Spawning
    private func spawnEnemy() {
        guard !bossSpawnTriggered else { return }
        let spawnX   = size.width + 80
        let lvlScale = CGFloat(max(0, currentLevel - 1))

        for (i, idx) in levelAEnemyIndices.enumerated() {
            let enemy = EnemyLevelA.make(levelIndex: idx)
            enemy.speedMultiplier    = 0.96 + lvlScale * 0.08
            enemy.fireRateMultiplier = 1.0  + Double(lvlScale) * 0.06
            enemy.waterY = waterY

            switch enemy.enemyType {
            case .ship:
                enemy.position = CGPoint(x: spawnX + CGFloat(i) * 110,
                                         y: waterY + GC.levelEnemySize.height * 0.30)
            case .airplane:
                let skyCenter = (waterY + 60 + size.height - 30) / 2
                let offset    = CGFloat(gaussianY.nextInt())
                enemy.minY    = waterY + 50
                enemy.maxY    = size.height - 22
                enemy.position = CGPoint(x: spawnX + CGFloat(i) * 110,
                                         y: min(enemy.maxY, max(enemy.minY, skyCenter + offset)))
            case .submarine:
                let subCenter = max(GC.enemySubMinY + 18, waterY * 0.50)
                let offset    = CGFloat(gaussianY.nextInt())
                enemy.minY    = GC.enemySubMinY
                enemy.maxY    = waterY - 22
                enemy.position = CGPoint(x: spawnX + CGFloat(i) * 110,
                                         y: min(enemy.maxY, max(enemy.minY, subCenter + offset)))
            }

            // Türe göre ateş davranışı
            let etype = enemy.enemyType
            enemy.onFire = { [weak self] pos, _ in
                guard let self, self.isPlaying else { return }
                switch etype {
                case .ship, .airplane:
                    self.addChild(DepthCharge.make(at: pos))
                    SoundManager.shared.playDepthCharge()
                case .submarine:
                    self.addChild(EnemyTorpedo.make(at: pos))
                    SoundManager.shared.playEnemyTorpedo()
                    SoundManager.shared.playSonar()
                }
            }
            addChild(enemy)
            enemies.append(enemy)
        }
    }

    private func spawnObstacle() {
        let allowedKinds = allowedObstacleKinds()
        guard !allowedKinds.isEmpty else { return }

        let spawnCount = min(1 + max(0, currentLevel - 3) / 3, 3)
        for index in 0..<spawnCount {
            let kind: ObstacleKind
            if currentLevel >= 4 {
                let sharkBias = min(66, 24 + currentLevel * 7)
                let roll = Int.random(in: 0..<100)
                if roll < sharkBias {
                    kind = Bool.random() ? .sharkLeft : .sharkRight
                } else {
                    let skyKinds = allowedKinds.filter { $0 != .sharkLeft && $0 != .sharkRight }
                    kind = skyKinds.randomElement() ?? .flamingo
                }
            } else {
                kind = allowedKinds.randomElement() ?? .flamingo
            }
            let spawnX = size.width + 80 + CGFloat(index) * 90
            let obs: Obstacle

            switch kind {
            case .sharkRight:
                let shark = SharkRight.make()
                let center = waterY * 0.45
                let offset = CGFloat(gaussianY.nextInt())
                shark.position = CGPoint(x: spawnX, y: min(waterY - 40, max(42, center + offset)))
                shark.speedMultiplier = 0.98 + CGFloat(currentLevel - 1) * 0.07
                scareDecoFish(near: shark.position)
                obs = shark

            case .sharkLeft:
                let shark = SharkLeft.make()
                let center = waterY * 0.45
                let offset = CGFloat(gaussianY.nextInt())
                shark.position = CGPoint(x: -GC.sharkSize.width - 20 - CGFloat(index) * 84,
                                         y: min(waterY - 40, max(42, center + offset)))
                shark.speedMultiplier = 0.98 + CGFloat(currentLevel - 1) * 0.07
                scareDecoFish(near: shark.position)
                obs = shark

            case .seagull:
                let bird = Seagull.make()
                bird.position = CGPoint(x: spawnX,
                                        y: CGFloat.random(in: size.height * 0.72...size.height - 26))
                bird.speedMultiplier = 0.98 + CGFloat(currentLevel - 1) * 0.06
                obs = bird

            case .flamingo:
                let flamingo = Flamingo.make()
                flamingo.position = CGPoint(x: spawnX, y: CGFloat.random(in: size.height * 0.66...size.height - 24))
                flamingo.speedMultiplier = 0.98 + CGFloat(currentLevel - 1) * 0.06
                obs = flamingo

            case .flamingoRight:
                let flamingo = FlamingoRight.make()
                flamingo.position = CGPoint(x: -GC.flamingoSize.width - 28 - CGFloat(index) * 56,
                                            y: CGFloat.random(in: size.height * 0.66...size.height - 24))
                flamingo.speedMultiplier = 0.98 + CGFloat(currentLevel - 1) * 0.06
                obs = flamingo
            }

            addChild(obs)
            obstacles.append(obs)
        }
    }

    // MARK: - Decorative Fish (vurulmayan, arka plan balıkları)
    private func spawnDecoFish() {
        // İlk bölümlerde daha sakin, sonra azar azar yoğunlaşır
        let minCount = min(1 + max(0, currentLevel - 2) / 4, 2)
        let maxCount = min(minCount + (currentLevel >= 6 ? 1 : 0), 3)
        let count = Int.random(in: minCount...maxCount)
        for i in 0..<count {
            let useLeft = Bool.random()
            let fish = useLeft
                ? DecoFish.makeLeft(sceneSize: size, waterY: waterY)
                : DecoFish.makeRight(sceneSize: size, waterY: waterY)
            // Küme içi hafif Y sapması
            fish.position.y += CGFloat(i) * 10
            if let sharkPoint = nearestSharkPoint(to: fish.position) {
                fish.flee(from: sharkPoint, sceneSize: size)
            }
            addChild(fish)
        }
    }

    private func nearestSharkPoint(to point: CGPoint) -> CGPoint? {
        var nearestPoint: CGPoint?
        var nearestDistance = CGFloat.greatestFiniteMagnitude

        for obstacle in obstacles where obstacle.kind == .sharkLeft || obstacle.kind == .sharkRight {
            let dx = obstacle.position.x - point.x
            let dy = obstacle.position.y - point.y
            let distance = hypot(dx, dy)
            if abs(dx) < 190 && abs(dy) < 100 && distance < nearestDistance {
                nearestDistance = distance
                nearestPoint = obstacle.position
            }
        }

        return nearestPoint
    }

    private func scareDecoFish(near dangerPoint: CGPoint) {
        children.compactMap { $0 as? DecoFish }.forEach { fish in
            let dx = abs(fish.position.x - dangerPoint.x)
            let dy = abs(fish.position.y - dangerPoint.y)
            if dx < 220 && dy < 100 {
                fish.flee(from: dangerPoint, sceneSize: size)
            }
        }
    }

    // MARK: - Enemy Fire
    private func enemyFire(from pos: CGPoint, kind: EnemyKind) {
        guard isPlaying else { return }
        let friendlyFireEnabled = currentLevel >= 4 && Int.random(in: 0..<1000) < 8
        switch kind {
        case .ship, .airplane, .airplane1, .airplane2, .airplane3:
            addChild(DepthCharge.make(at: pos, canFriendlyFire: friendlyFireEnabled))
            SoundManager.shared.playDepthCharge()
        case .enemySub:
            addChild(EnemyTorpedo.make(at: pos, canFriendlyFire: friendlyFireEnabled))
            SoundManager.shared.playEnemyTorpedo()
        }
    }

    // MARK: - Player Weapons
    private func fireTorpedo() {
        guard isPlaying else { return }
        guard hud.consumeTorpedoAmmo() else {
            isFiringTorpedo = false
            hud.highlightButton(hud.torpedoButton, on: false)
            return
        }
        levelTorpedoesFired += 1
        let left = player.facingLeft
        let offsetX = left ? -GC.playerSize.width / 2 : GC.playerSize.width / 2
        let pos = CGPoint(x: player.position.x + offsetX, y: player.position.y)
        addChild(Torpedo.make(at: pos, facingLeft: left))
        SoundManager.shared.playPlayerTorpedo()
        HapticManager.shared.fireWeapon()
        flashButton(hud.torpedoButton)
    }

    private func fireMissile() {
        guard isPlaying else { return }
        guard hud.consumeMissileAmmo() else {
            isFiringMissile = false
            hud.highlightButton(hud.missileButton, on: false)
            return
        }
        levelMissilesFired += 1
        let left = player.facingLeft
        let offsetX: CGFloat = left ? -10 : 10
        let pos = CGPoint(x: player.position.x + offsetX, y: player.position.y + GC.playerSize.height / 2)
        let missile = Missile.make(at: pos, facingLeft: left)
        addChild(missile)
        missiles.append(missile)
        SoundManager.shared.playMissile()
        HapticManager.shared.fireWeapon()
        flashButton(hud.missileButton)
    }

    // MARK: - App Store Review
    private func requestReviewIfAppropriate() {
        let key = "lastReviewRequestDate"
        let minDaysBetweenRequests = 30
        if let last = UserDefaults.standard.object(forKey: key) as? Date {
            let daysSince = Calendar.current.dateComponents([.day], from: last, to: Date()).day ?? 0
            guard daysSince >= minDaysBetweenRequests else { return }
        }
        UserDefaults.standard.set(Date(), forKey: key)

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let scene = self, let windowScene = scene.view?.window?.windowScene else { return }
            if #available(iOS 16.0, tvOS 16.0, macOS 13.0, *) {
                SKStoreReviewController.requestReview(in: windowScene)
            } else {
                SKStoreReviewController.requestReview()
            }
        }
    }

    private func flashButton(_ btn: SKShapeNode) {
        btn.run(SKAction.sequence([
            SKAction.scale(to: 1.2, duration: 0.05),
            SKAction.scale(to: 1.0, duration: 0.1)
        ]))
    }

    private var noAmmoFlashActive = false

    private func showNoAmmoFlash(weapon: String) {
        guard !noAmmoFlashActive else { return }
        noAmmoFlashActive = true
        HapticManager.shared.noAmmo()

        let cx = size.width / 2
        let cy = size.height / 2

        // Dim background pulse
        let dimBg = SKSpriteNode(color: UIColor(red: 0.6, green: 0.05, blue: 0.05, alpha: 0.0),
                                 size: CGSize(width: size.width * 0.72, height: 72))
        dimBg.position = CGPoint(x: cx, y: cy)
        dimBg.zPosition = 90
        dimBg.alpha = 0
        addChild(dimBg)

        // Icon + main text
        let icon = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        icon.text = "⛔"
        icon.fontSize = 36
        icon.position = CGPoint(x: cx - 130, y: cy - 8)
        icon.verticalAlignmentMode = .center
        icon.horizontalAlignmentMode = .center
        icon.zPosition = 91
        icon.alpha = 0
        addChild(icon)

        let mainLbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        mainLbl.text = "NO \(weapon)!"
        mainLbl.fontSize = 32
        mainLbl.fontColor = UIColor(red: 1.0, green: 0.22, blue: 0.22, alpha: 1)
        mainLbl.position = CGPoint(x: cx + 18, y: cy + 8)
        mainLbl.horizontalAlignmentMode = .center
        mainLbl.verticalAlignmentMode = .center
        mainLbl.zPosition = 91
        mainLbl.alpha = 0
        addChild(mainLbl)

        let subLbl = SKLabelNode(fontNamed: "Courier-Bold")
        subLbl.text = "collect bonus boxes for more ammo"
        subLbl.fontSize = 13
        subLbl.fontColor = UIColor(red: 1.0, green: 0.80, blue: 0.30, alpha: 0.92)
        subLbl.position = CGPoint(x: cx + 18, y: cy - 16)
        subLbl.horizontalAlignmentMode = .center
        subLbl.verticalAlignmentMode = .center
        subLbl.zPosition = 91
        subLbl.alpha = 0
        addChild(subLbl)

        let nodes: [SKNode] = [dimBg, icon, mainLbl, subLbl]

        // Shake + pop-in
        let shakeX: CGFloat = 7
        let shake = SKAction.sequence([
            .moveBy(x: -shakeX, y: 0, duration: 0.04),
            .moveBy(x:  shakeX * 2, y: 0, duration: 0.04),
            .moveBy(x: -shakeX * 2, y: 0, duration: 0.04),
            .moveBy(x:  shakeX, y: 0, duration: 0.04)
        ])

        for node in nodes {
            node.run(.sequence([
                .fadeIn(withDuration: 0.10),
                .run { if node === mainLbl { node.run(shake) } }
            ]))
        }
        dimBg.run(.sequence([.fadeAlpha(to: 0.55, duration: 0.10)]))

        // Hold then fade out
        let hold: TimeInterval = 1.6
        for node in nodes {
            node.run(.sequence([
                .wait(forDuration: hold),
                .fadeOut(withDuration: 0.35),
                .removeFromParent()
            ]))
        }

        run(.sequence([
            .wait(forDuration: hold + 0.40),
            .run { [weak self] in self?.noAmmoFlashActive = false }
        ]))
    }

    private func stopSoundForPlayerProjectile(_ node: SKNode?) {
        switch node {
        case is Missile:
            SoundManager.shared.stop("missile")
        case is Torpedo:
            SoundManager.shared.stop("torpedoPlayer")
        default:
            break
        }
    }

    private func stopSoundForEnemyProjectile(_ node: SKNode?) {
        switch node {
        case is DepthCharge:
            SoundManager.shared.stop("depthcharge")
        case is EnemyTorpedo:
            SoundManager.shared.stop("torpedoEnemy")
        default:
            break
        }
    }

    // MARK: - Physics Contacts
    func didBegin(_ contact: SKPhysicsContact) {
        let a = contact.bodyA
        let b = contact.bodyB
        let pt = contact.contactPoint

        if isContact(a, b, cat1: PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile,
                     cat2: PhysicsCategory.enemy) {
            let proj = nodeWithCategory(a, b, category: PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile)
            let enNode = nodeWithCategory(a, b, category: PhysicsCategory.enemy)
            if let proj {
                if let boss = enNode as? EnemyBoss {
                    // Boss: HP'yi düşür — hitBoss kendi removeFromParent vs yapar
                    hitBoss(boss, with: proj, at: pt)
                } else if let en = enNode as? Enemy {
                    if proj is Torpedo { levelTorpedoesHit += 1 }
                    else if proj is Missile { levelMissilesHit += 1 }
                    stopSoundForPlayerProjectile(proj)
                    proj.removeFromParent()
                    missiles.removeAll { $0 === proj }
                    destroyEnemy(en, at: pt)
                }
            }
        }
        else if isContact(a, b, cat1: PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile,
                          cat2: PhysicsCategory.enemyProjectile) {
            let proj = nodeWithCategory(a, b, category: PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile)
            let enemyProj = nodeWithCategory(a, b, category: PhysicsCategory.enemyProjectile)
            if let proj {
                stopSoundForPlayerProjectile(proj)
                proj.removeFromParent()
                missiles.removeAll { $0 === proj }
            }
            stopSoundForEnemyProjectile(enemyProj)
            enemyProj?.removeFromParent()
            showProjectileClashExplosion(at: pt)
            SoundManager.shared.playChip()
        }
        else if isContact(a, b, cat1: PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile,
                          cat2: PhysicsCategory.terrain) {
            let proj = nodeWithCategory(a, b, category: PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile)
            if let proj {
                stopSoundForPlayerProjectile(proj)
                let impactPoint = proj.position
                proj.removeFromParent()
                missiles.removeAll { $0 === proj }
                showExplosion(at: impactPoint, isPenalty: true, size: 44)
            }
        }
        else if isContact(a, b, cat1: PhysicsCategory.enemyProjectile,
                          cat2: PhysicsCategory.terrain) {
            let enemyProj = nodeWithCategory(a, b, category: PhysicsCategory.enemyProjectile)
            let impactPoint = enemyProj?.position ?? pt
            stopSoundForEnemyProjectile(enemyProj)
            enemyProj?.removeFromParent()
            showExplosion(at: impactPoint, isPenalty: true, size: 48)
            SoundManager.shared.playUnderwaterBlast()
            SoundManager.shared.playChip()
        }
        else if isContact(a, b, cat1: PhysicsCategory.enemyProjectile,
                          cat2: PhysicsCategory.enemy) {
            let enemyProj = nodeWithCategory(a, b, category: PhysicsCategory.enemyProjectile)
            let enemy = nodeWithCategory(a, b, category: PhysicsCategory.enemy) as? Enemy
            let canFriendlyFire = (enemyProj?.userData?["friendlyFire"] as? Bool) == true
            let isArmed = (enemyProj?.userData?["friendlyFireArmed"] as? Bool) == true
            if canFriendlyFire, isArmed, let enemy {
                stopSoundForEnemyProjectile(enemyProj)
                enemyProj?.removeFromParent()
                destroyEnemy(enemy, at: pt)
            }
        }
        else if isContact(a, b, cat1: PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile,
                          cat2: PhysicsCategory.obstacle) {
            let proj = nodeWithCategory(a, b, category: PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile)
            let obs  = nodeWithCategory(a, b, category: PhysicsCategory.obstacle) as? Obstacle
            if let proj, let obs {
                stopSoundForPlayerProjectile(proj)
                proj.removeFromParent()
                missiles.removeAll { $0 === proj }
                hitObstacle(obs, at: pt)
            }
        }
        else if isContact(a, b, cat1: PhysicsCategory.enemyProjectile, cat2: PhysicsCategory.player) {
            let enemyProj = nodeWithCategory(a, b, category: PhysicsCategory.enemyProjectile)
            stopSoundForEnemyProjectile(enemyProj)
            enemyProj?.removeFromParent()
            playerHit(at: pt)
        }
        else if isContact(a, b, cat1: PhysicsCategory.player, cat2: PhysicsCategory.enemy) {
            let enNode = nodeWithCategory(a, b, category: PhysicsCategory.enemy)
            if let boss = enNode as? EnemyBoss {
                // Boss'a çarpınca sadece oyuncu hasar alır — boss sağlam kalır
                playerHit(at: pt)
            } else if let en = enNode as? Enemy {
                destroyEnemy(en, at: en.position)
                playerHit(at: pt)
            }
        }
        else if isContact(a, b, cat1: PhysicsCategory.player, cat2: PhysicsCategory.obstacle) {
            let obs = nodeWithCategory(a, b, category: PhysicsCategory.obstacle) as? Obstacle
            if let obs { playerCollided(with: obs, at: pt) }
        }
        else if isContact(a, b, cat1: PhysicsCategory.player, cat2: PhysicsCategory.terrain) {
            playerHit(at: player.position, terrainImpact: true)
        }
        else if isContact(a, b, cat1: PhysicsCategory.player, cat2: PhysicsCategory.bonusBox) {
            let box = nodeWithCategory(a, b, category: PhysicsCategory.bonusBox) as? BonusBox
            if let box { catchBonusBox(box) }
        }
        else if isContact(a, b, cat1: PhysicsCategory.player, cat2: PhysicsCategory.bossBomb) {
            let bomb = nodeWithCategory(a, b, category: PhysicsCategory.bossBomb)
            bomb?.removeFromParent()
            playerHit(at: pt)
        }
    }

    private func isContact(_ a: SKPhysicsBody, _ b: SKPhysicsBody, cat1: UInt32, cat2: UInt32) -> Bool {
        ((a.categoryBitMask & cat1 != 0) && (b.categoryBitMask & cat2 != 0)) ||
        ((b.categoryBitMask & cat1 != 0) && (a.categoryBitMask & cat2 != 0))
    }

    private func nodeWithCategory(_ a: SKPhysicsBody, _ b: SKPhysicsBody, category: UInt32) -> SKNode? {
        if a.categoryBitMask & category != 0 { return a.node }
        if b.categoryBitMask & category != 0 { return b.node }
        return nil
    }

    // MARK: - Hit Reactions
    private func destroyEnemy(_ enemy: Enemy, at point: CGPoint) {
        guard enemy.parent != nil else { return }
        if enemy is EnemySubmarine {
            SoundManager.shared.stop("sonar")
        }
        // Agent sisteminden çıkar
        if let plane = enemy as? EnemyAirplane { agentSystem.removeComponent(plane.agent) }
        if let sub   = enemy as? EnemySubmarine { agentSystem.removeComponent(sub.agent) }
        enemies.removeAll { $0 === enemy }
        enemy.removeFromParent()
        hud.addScore(enemy.points)
        levelEnemiesKilled += 1
        levelEnemyScore += enemy.points
        nextLevelIfNeeded()
        showExplosion(at: point, isPenalty: false)
        showScorePopup(enemy.points, at: point, positive: true)
        SoundManager.shared.playChip()
        HapticManager.shared.explosion()

        // ── Bonus kutu kontrolü ────────────────────────────────────────
        checkBonusBoxDrop(for: enemy, at: point)
    }

    private func checkBonusBoxDrop(for enemy: Enemy, at point: CGPoint) {
        // EnemyLevelA için tür bilgisini kullan; eski düşmanlar için EnemyKind
        let isAirborne: Bool
        if let lvl = enemy as? EnemyLevelA {
            isAirborne = lvl.enemyType == .airplane
        } else {
            isAirborne = enemy.kind.isAirborne
        }
        if isAirborne {
            planeKillCount += 1
            if planeKillCount >= nextPlaneBoxAt {
                planeKillCount  = 0
                nextPlaneBoxAt  = Int.random(in: 1...5)
                spawnBonusBox(at: point, isPlane: true)
            }
        } else {
            // Gemi veya denizaltı (EnemyLevelA ship/sub, ya da eski Enemy)
            let isShipOrSub: Bool
            if let lvl = enemy as? EnemyLevelA {
                isShipOrSub = lvl.enemyType == .ship || lvl.enemyType == .submarine
            } else {
                isShipOrSub = (enemy.kind == .ship || enemy.kind == .enemySub)
            }
            if isShipOrSub {
                shipKillCount += 1
                if shipKillCount >= nextShipBoxAt {
                    shipKillCount = 0
                    nextShipBoxAt = Int.random(in: 1...5)
                    spawnBonusBox(at: point, isPlane: false)
                }
            }
        }
    }

    private func spawnBonusBox(at position: CGPoint, isPlane: Bool) {
        let box = BonusBox.make(at: position, isPlane: isPlane)
        // Heart türündeyse max can kontrolü yap; silah ödülleri her zaman çıkabilir
        if case .heart = box.reward, hud.lives >= GC.maxLives { return }
        addChild(box)
        bonusBoxes.append(box)
    }

    private func catchBonusBox(_ box: BonusBox) {
        guard box.parent != nil else { return }
        bonusBoxes.removeAll { $0 === box }
        let origin = box.position
        let reward = box.reward
        box.removeFromParent()
        HapticManager.shared.bonusCollect()
        animateBonusPickup(reward: reward, from: origin)
    }

    // MARK: - Bonus Animasyonları

    private func animateBonusPickup(reward: BonusReward, from origin: CGPoint) {
        let iconTexture: SKTexture
        let iconSize:    CGSize
        let targetPos:   CGPoint
        let popupText:   String
        let popupColor:  UIColor

        switch reward {
        case .heart:
            iconTexture = SpriteFactory.heartTexture()
            iconSize    = CGSize(width: 36, height: 36)
            targetPos   = hud.livesLabelScenePosition()
            popupText   = "+1 ❤️"
            popupColor  = UIColor(red: 1.0, green: 0.25, blue: 0.35, alpha: 1)

        case .missile:
            iconTexture = SpriteFactory.missile()
            iconSize    = CGSize(width: 48, height: 18)
            targetPos   = hud.missileAmmoPosition(in: self)
            popupText   = "+25 FÜZE"
            popupColor  = UIColor(red: 1.0, green: 0.78, blue: 0.22, alpha: 1)

        case .torpedo:
            iconTexture = SpriteFactory.torpedo()
            iconSize    = CGSize(width: 48, height: 16)
            targetPos   = hud.torpedoAmmoPosition(in: self)
            popupText   = "+25 TORPİDO"
            popupColor  = UIColor(red: 0.3, green: 0.88, blue: 1.0, alpha: 1)
        }

        // İkon sprite
        let icon = SKSpriteNode(texture: iconTexture)
        icon.size      = iconSize
        icon.position  = origin
        icon.zPosition = ZPos.hud - 1
        addChild(icon)

        // Popup yazısı
        let popup = SKLabelNode(fontNamed: "Courier-Bold")
        popup.text      = popupText
        popup.fontSize  = 18
        popup.fontColor = popupColor
        popup.position  = CGPoint(x: origin.x, y: origin.y + 28)
        popup.zPosition = ZPos.hud
        addChild(popup)
        popup.run(.sequence([
            .group([.moveBy(x: 0, y: 30, duration: 0.55), .fadeOut(withDuration: 0.55)]),
            .removeFromParent()
        ]))

        // İkon: büyü → hedefe uç → küçül → ödülü uygula
        icon.run(.sequence([
            .group([
                .scale(to: 1.5, duration: 0.12),
                .fadeAlpha(to: 1.0, duration: 0.08)
            ]),
            .wait(forDuration: 0.06),
            .group([
                .move(to: targetPos, duration: 0.42),
                .sequence([
                    .wait(forDuration: 0.08),
                    .scale(to: 0.2, duration: 0.34)
                ])
            ]),
            .run { [weak self] in
                guard let self else { return }
                switch reward {
                case .heart:    self.hud.gainLife()
                case .missile:  self.hud.addAmmo(torpedo: 0,  missile: 25)
                case .torpedo:  self.hud.addAmmo(torpedo: 25, missile: 0)
                }
                SoundManager.shared.playClap()
            },
            .removeFromParent()
        ]))
    }

    private func hitObstacle(_ obs: Obstacle, at point: CGPoint) {
        guard obs.parent != nil else { return }
        obstacles.removeAll { $0 === obs }
        obs.removeFromParent()
        switch obs.kind {
        case .sharkLeft, .sharkRight:
            SoundManager.shared.playBark()
            levelSharksHit += 1
            levelSharkPenalty += abs(GC.sharkPenalty)
        case .seagull, .flamingo, .flamingoRight:
            SoundManager.shared.playCiyk()
            levelBirdsHit += 1
            levelBirdPenalty += abs(obs.penalty)
        }
        hud.addScore(obs.penalty)
        nextLevelIfNeeded()
        showProjectileClashExplosion(at: point)
        showScorePopup(obs.penalty, at: point, positive: false)
    }

    private func playerCollided(with obs: Obstacle, at point: CGPoint) {
        if obs.kind == .sharkLeft || obs.kind == .sharkRight {
            guard obs.parent != nil else { return }
            obstacles.removeAll { $0 === obs }
            obs.removeFromParent()
            SoundManager.shared.playBark()
            showProjectileClashExplosion(at: point)
            levelSharksHit += 1
            levelSharkPenalty += abs(GC.sharkPenalty)
            hud.addScore(GC.sharkCollisionPenalty)
            nextLevelIfNeeded()
            showScorePopup(GC.sharkCollisionPenalty, at: point, positive: false)
            return
        }

        hitObstacle(obs, at: obs.position)
        playerHit(at: point)
    }

    private func playerHit(at point: CGPoint, terrainImpact: Bool = false) {
        guard !player.isInvincible else { return }
        player.takeHit()
        HapticManager.shared.playerHit()
        if terrainImpact {
            SoundManager.shared.playHullCrash()
            showTerrainCrashEffect(at: player.position)
        } else {
            SoundManager.shared.playPlayerHit()
            showExplosion(at: player.position, isPenalty: false, size: 60)
        }

        // Ekran sarsıntısı
        run(SKAction.sequence([
            SKAction.moveBy(x: terrainImpact ? -14 : -8, y:  terrainImpact ? 7 : 5, duration: 0.04),
            SKAction.moveBy(x: terrainImpact ? 14 : 8, y: terrainImpact ? -7 : -5, duration: 0.04),
            SKAction.moveBy(x: terrainImpact ? -9 : -5, y:  terrainImpact ? 4 : 3, duration: 0.04),
            SKAction.moveBy(x: terrainImpact ? 9 : 5, y: terrainImpact ? -4 : -3, duration: 0.04),
            SKAction.moveBy(x:  0, y:  0, duration: 0.0)
        ]))

        if hud.loseLife() {
            // GKStateMachine ile geçiş — GameOverState.didEnter → triggerGameOver()
            stateMachine.enter(GameOverState.self)
        }
    }

    // MARK: - Visual Effects
    private func showExplosion(at point: CGPoint, isPenalty: Bool, size: CGFloat = 90) {
        if isPenalty {
            // Obstacle ceza patlaması — programatik mor animasyon
            let frames = SpriteFactory.penaltyExplosionFrames()
            let node = SKSpriteNode(texture: frames[0])
            node.size = CGSize(width: 55, height: 55)
            node.position  = point
            node.zPosition = ZPos.explosion
            addChild(node)
            node.run(SKAction.sequence([
                SKAction.animate(with: frames, timePerFrame: 0.07),
                SKAction.removeFromParent()
            ]))
        } else {
            // blow1→blow5 sıralı frame animasyonu
            let frames = SpriteFactory.explosionFrames()
            let node   = SKSpriteNode(texture: frames[0])
            node.size      = CGSize(width: size, height: size)
            node.position  = point
            node.zPosition = ZPos.explosion
            addChild(node)
            node.run(SKAction.sequence([
                SKAction.animate(with: frames, timePerFrame: 0.07, resize: false, restore: false),
                SKAction.fadeOut(withDuration: 0.12),
                SKAction.removeFromParent()
            ]))
        }

        // Su sıçraması — su yüzeyine yakınsa
        if abs(point.y - waterY) < 70 {
            let splashFrames = SpriteFactory.splashFrames()
            let splash = SKSpriteNode(texture: splashFrames[0])
            splash.size      = CGSize(width: 55, height: 65)
            splash.position  = CGPoint(x: point.x, y: waterY)
            splash.zPosition = ZPos.waterLine + 2
            addChild(splash)
            splash.run(SKAction.sequence([
                SKAction.animate(with: splashFrames, timePerFrame: 0.08),
                SKAction.removeFromParent()
            ]))
        }
    }

    private func showProjectileClashExplosion(at point: CGPoint) {
        let frames = SpriteFactory.projectileClashExplosionFrames()
        guard let first = frames.first else { return }

        let node = SKSpriteNode(texture: first)
        node.size = CGSize(width: 30, height: 30)
        node.position = point
        node.zPosition = ZPos.explosion
        addChild(node)
        node.run(.sequence([
            .animate(with: frames, timePerFrame: 0.06, resize: false, restore: false),
            .fadeOut(withDuration: 0.08),
            .removeFromParent()
        ]))
    }

    private func showTerrainCrashEffect(at point: CGPoint) {
        showExplosion(at: point, isPenalty: false, size: 118)

        let metalFlash = SKShapeNode(circleOfRadius: 34)
        metalFlash.fillColor = UIColor(red: 1.0, green: 0.95, blue: 0.78, alpha: 0.24)
        metalFlash.strokeColor = UIColor(red: 0.95, green: 0.97, blue: 1.0, alpha: 0.95)
        metalFlash.lineWidth = 4
        metalFlash.position = point
        metalFlash.zPosition = ZPos.explosion + 2
        addChild(metalFlash)
        metalFlash.run(.sequence([
            .group([
                .scale(to: 2.4, duration: 0.20),
                .fadeOut(withDuration: 0.20)
            ]),
            .removeFromParent()
        ]))

        for index in 0..<8 {
            let shard = SKShapeNode(rectOf: CGSize(width: CGFloat.random(in: 10...18), height: 3), cornerRadius: 1)
            shard.fillColor = UIColor(red: 0.86, green: 0.92, blue: 1.0, alpha: 1)
            shard.strokeColor = UIColor(red: 1.0, green: 0.76, blue: 0.30, alpha: 1)
            shard.lineWidth = 1.2
            shard.position = point
            shard.zPosition = ZPos.explosion + 3
            addChild(shard)

            let angle = CGFloat(index) * (.pi * 2 / 8) + CGFloat.random(in: -0.18...0.18)
            let distance = CGFloat.random(in: 42...88)
            let destination = CGPoint(x: point.x + cos(angle) * distance, y: point.y + sin(angle) * distance)
            shard.run(.sequence([
                .group([
                    .move(to: destination, duration: 0.26),
                    .rotate(byAngle: CGFloat.random(in: -1.8...1.8), duration: 0.26),
                    .fadeOut(withDuration: 0.26)
                ]),
                .removeFromParent()
            ]))
        }
    }

    private func showScorePopup(_ score: Int, at point: CGPoint, positive: Bool) {
        let label = SKLabelNode(fontNamed: "Courier-Bold")
        label.text = positive ? "+\(score)" : "\(score)"
        label.fontSize = 22
        label.fontColor = positive ? UIColor(red: 0.2, green: 1.0, blue: 0.3, alpha: 1)
                                   : UIColor(red: 1.0, green: 0.2, blue: 0.2, alpha: 1)
        label.position = CGPoint(x: point.x, y: point.y + 20)
        label.zPosition = ZPos.explosion + 1
        addChild(label)
        label.run(SKAction.sequence([
            SKAction.group([
                SKAction.moveBy(x: 0, y: 50, duration: 0.8),
                SKAction.fadeOut(withDuration: 0.8)
            ]),
            SKAction.removeFromParent()
        ]))
    }

    // MARK: - Game Over (GameOverState.didEnter tarafından çağrılır)
    func triggerGameOver() {
        SoundManager.shared.stopBackgroundMusic()
        SoundManager.shared.stopAllEffects()
        showExplosion(at: player.position, isPenalty: false, size: 100)
        player.removeFromParent()

        if currentLevel >= 2 && hud.score >= 500 { requestReviewIfAppropriate() }

        // Patlama efekti görünsün, sonra gameover videosu başlasın
        run(.sequence([
            .wait(forDuration: 1.4),
            .run { [weak self] in self?.showGameOverVideo() }
        ]))
    }

    // MARK: - Game Over Video
    private func showGameOverVideo() {
        let url = Bundle.main.url(forResource: "gameover", withExtension: "mp4")
                ?? Bundle.main.url(forResource: "gameover", withExtension: "mov")

        guard let url else {
            // Video yoksa direkt geçiş
            presentGameOverScene()
            return
        }

        let player = AVPlayer(url: url)
        player.isMuted = false

        let videoNode = SKVideoNode(avPlayer: player)
        videoNode.size      = size
        videoNode.position  = CGPoint(x: size.width / 2, y: size.height / 2)
        videoNode.zPosition = ZPos.hud + 50   // her şeyin üstünde
        videoNode.alpha     = 0
        videoNode.name      = "gameOverVideoNode"
        addChild(videoNode)

        videoNode.run(.fadeIn(withDuration: 0.35))
        player.play()

        // Video bitince GameOverScene'e geç
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object:  player.currentItem,
            queue:   .main
        ) { [weak self] _ in
            self?.onGameOverVideoEnded()
        }

        // Güvenlik timeout: 20 sn
        run(.sequence([
            .wait(forDuration: 20),
            .run { [weak self] in self?.onGameOverVideoEnded() }
        ]), withKey: "gameOverVideoTimeout")
    }

    private func onGameOverVideoEnded() {
        removeAction(forKey: "gameOverVideoTimeout")
        NotificationCenter.default.removeObserver(
            self, name: .AVPlayerItemDidPlayToEndTime, object: nil)
        childNode(withName: "gameOverVideoNode")?.removeFromParent()
        presentGameOverScene()
    }

    private func presentGameOverScene() {
        let score = hud.score
        let sz    = size
        view?.presentScene(
            { let s = GameOverScene(size: sz, score: score); s.scaleMode = .resizeFill; return s }(),
            transition: SKTransition.fade(withDuration: 0.8)
        )
    }

    // MARK: - Touch Handling (iOS only — tvOS uses GameControllerManager)
    #if os(iOS)
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let loc = touch.location(in: self)
            let nodes = self.nodes(at: loc)

            // Level sonu istatistik ekranına tap
            if childNode(withName: "levelEndOverlay") != nil {
                levelOverlay?.removeFromParent()
                levelOverlay = nil
                runAmmoBonusSequence(reward: ammoReward(forNextLevel: currentLevel))
                return
            }

            guard !isLevelTransitioning else { continue }

            // HUD button checks
            for node in nodes {
                if node.name == "soundBtn" {
                    SoundManager.shared.cycleSoundMode()
                    hud.updateSoundButtonLabel()
                    return
                }
                if node.name == "pauseBtn" {
                    togglePause()
                    return
                }
            }

            let touchID = ObjectIdentifier(touch)
            hud.joystick.handleTouchBegan(touch, in: self)

            let hudLoc = touch.location(in: hud)

            if hud.torpedoButton.contains(hudLoc) {
                HapticManager.shared.tapButton()
                recordCheatInput(.torpedo)
                if hud.hasTorpedoAmmo() {
                    torpedoTouchID = touchID; isFiringTorpedo = true
                    hud.highlightButton(hud.torpedoButton, on: true)
                    if torpedoCooldown <= 0 { fireTorpedo(); torpedoCooldown = torpedoInterval }
                } else {
                    showNoAmmoFlash(weapon: "TORPEDOES")
                }
                continue
            }
            if hud.missileButton.contains(hudLoc) {
                HapticManager.shared.tapButton()
                recordCheatInput(.rocket)
                if hud.hasMissileAmmo() {
                    missileTouchID = touchID; isFiringMissile = true
                    hud.highlightButton(hud.missileButton, on: true)
                    if missileCooldown <= 0 { fireMissile(); missileCooldown = missileInterval }
                } else {
                    showNoAmmoFlash(weapon: "MISSILES")
                }
                continue
            }
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches { hud.joystick.handleTouchMoved(touch, in: self) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let id = ObjectIdentifier(touch)
            hud.joystick.handleTouchEnded(touch)
            if id == torpedoTouchID { torpedoTouchID = nil; isFiringTorpedo = false; hud.highlightButton(hud.torpedoButton, on: false) }
            if id == missileTouchID { missileTouchID = nil; isFiringMissile = false; hud.highlightButton(hud.missileButton, on: false) }
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        touchesEnded(touches, with: event)
    }
    #endif  // os(iOS)

    private func togglePause() {
        if stateMachine.currentState is PausedState {
            stateMachine.enter(PlayingState.self)
            hud.setPauseIcon(isPaused: false)
        } else if stateMachine.currentState is PlayingState {
            stateMachine.enter(PausedState.self)
            hud.setPauseIcon(isPaused: true)
        }
    }
}
