import SpriteKit
import GameplayKit

// MARK: - Base Enemy
class Enemy: SKSpriteNode {
    let kind: EnemyKind
    let points: Int
    var fireTimer: TimeInterval = 0
    var fireInterval: TimeInterval = 3.0
    var fireRateMultiplier: Double = 1.0
    var speedMultiplier: CGFloat = 1.0
    var onFire: ((CGPoint, EnemyKind) -> Void)?

    init(kind: EnemyKind) {
        self.kind = kind
        switch kind {
        case .ship:                                            points = GC.shipPoints
        case .airplane, .airplane1, .airplane2, .airplane3:   points = GC.airplanePoints
        case .enemySub:                                        points = GC.subPoints
        }
        super.init(texture: nil, color: .clear, size: .zero)
        self.name = "enemy"
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    func setupPhysics() {
        let body = SKPhysicsBody(rectangleOf: CGSize(width: size.width * 0.8, height: size.height * 0.7))
        body.isDynamic = true
        body.affectedByGravity = false
        body.allowsRotation = false
        body.categoryBitMask    = PhysicsCategory.enemy
        body.contactTestBitMask = PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile
        body.collisionBitMask   = PhysicsCategory.none
        physicsBody = body
    }

    // Alt sınıflar override eder; temel fire timer burada
    func update(deltaTime dt: TimeInterval, playerPos: CGPoint) {
        fireTimer += dt * fireRateMultiplier
        if fireTimer >= fireInterval {
            fireTimer = 0
            onFire?(position, kind)
        }
    }
}

// MARK: - Ship
// Basit yatay kaydırma — GKAgent gerekmez, su yüzeyinde sabit kalır
final class EnemyShip: Enemy {

    static func make(level: Int) -> EnemyShip {
        let node = EnemyShip(kind: .ship)
        node.texture = SpriteFactory.enemyShip(level: level)
        node.size = GC.shipSize
        node.zPosition = ZPos.surface
        node.fireInterval = Double.random(in: 2.4...4.4)
        node.setupPhysics()
        return node
    }

    override func update(deltaTime dt: TimeInterval, playerPos: CGPoint) {
        position.x -= (GC.scrollSpeed + GC.shipSpeed) * speedMultiplier * CGFloat(dt)
        super.update(deltaTime: dt, playerPos: playerPos)
    }
}

// MARK: - Airplane  (GKAgent2D: seek player + wander)
// Uçak oyuncuya doğru sinüs hareketi yapar; agent Y ekseninde akıllıca manevra yapar
final class EnemyAirplane: Enemy, GKAgentDelegate {

    let agent = GKAgent2D()

    // GameScene tarafından atanır (sky zone sınırları)
    var minY: CGFloat = 0
    var maxY: CGFloat = 500

    private var driftPhase: CGFloat = .random(in: 0...(2 * .pi))
    private var baseY: CGFloat = 0

    static func make(kind: EnemyKind = .airplane, level: Int) -> EnemyAirplane {
        let node = EnemyAirplane(kind: kind)
        node.texture = SpriteFactory.enemyAirplane(kind: kind)
        node.size = GC.airplaneSize
        node.zPosition = ZPos.sky
        node.fireInterval = Double.random(in: 2.8...5.4)
        node.setupPhysics()
        return node
    }

    /// GameScene bu metodu çağırarak agent'ı player'a bağlar
    func configureAgent(playerAgent: GKAgent2D, yMin: CGFloat, yMax: CGFloat) {
        minY = yMin
        maxY = yMax
        baseY = position.y

        agent.delegate = self
        agent.mass = 0.15
        agent.maxSpeed = Float(GC.scrollSpeed + GC.airplaneSpeed) * 1.1
        agent.maxAcceleration = 65
        agent.radius = Float(max(GC.airplaneSize.width, GC.airplaneSize.height) / 2)
        agent.position = vector_float2(Float(position.x), Float(position.y))

        // Seek: oyuncuyu takip et  |  Wander: organik hareket
        let seek   = GKGoal(toSeekAgent: playerAgent)
        let wander = GKGoal(toWander: 55)
        agent.behavior = GKBehavior(weightedGoals: [seek: 0.6, wander: 0.4])
    }

    // MARK: GKAgentDelegate
    func agentWillUpdate(_ agent: GKAgent) {
        // Sprite → agent (hedef hesaplamaları için güncel pozisyon)
        self.agent.position = vector_float2(Float(position.x), Float(position.y))
    }

    func agentDidUpdate(_ agent: GKAgent) {
        let targetY = min(maxY, max(minY, CGFloat(self.agent.position.y)))
        baseY += (targetY - baseY) * 0.12
    }

    override func update(deltaTime dt: TimeInterval, playerPos: CGPoint) {
        position.x -= (GC.scrollSpeed + GC.airplaneSpeed) * speedMultiplier * CGFloat(dt)
        driftPhase += CGFloat(dt) * 2.2
        let driftY = sin(driftPhase) * 10
        position.y = min(maxY, max(minY, baseY + driftY))

        // Hareket agentSystem.update()'te yapılır; sadece fire timer burada
        fireTimer += dt * fireRateMultiplier
        if fireTimer >= fireInterval {
            fireTimer = 0
            onFire?(position, kind)
        }
    }
}

// MARK: - Enemy Submarine  (GKAgent2D: aktif av — oyuncuyu Y ekseninde izler)
// Denizaltı oyuncunun derinliğini takip etmeye çalışır; yüksek seek ağırlığı
final class EnemySubmarine: Enemy, GKAgentDelegate {

    let agent = GKAgent2D()

    var minY: CGFloat = 0
    var maxY: CGFloat = 200
    var waterY: CGFloat = 200   // GameScene tarafından set edilir

    static func make() -> EnemySubmarine {
        let node = EnemySubmarine(kind: .enemySub)
        node.texture = SpriteFactory.enemySub()
        node.size = GC.enemySubSize
        node.zPosition = ZPos.underwater
        node.fireInterval = Double.random(in: 2.3...3.9)
        node.setupPhysics()
        return node
    }

    func configureAgent(playerAgent: GKAgent2D, yMin: CGFloat, yMax: CGFloat) {
        minY = yMin
        maxY = yMax

        agent.delegate = self
        agent.mass = 0.2
        agent.maxSpeed = Float(GC.scrollSpeed + GC.enemySubSpeed)
        agent.maxAcceleration = 50
        agent.radius = Float(max(GC.enemySubSize.width, GC.enemySubSize.height) / 2)
        agent.position = vector_float2(Float(position.x), Float(position.y))

        // Denizaltı agresif av: seek ağırlığı yüksek, az wander
        let seek   = GKGoal(toSeekAgent: playerAgent)
        let wander = GKGoal(toWander: 28)
        agent.behavior = GKBehavior(weightedGoals: [seek: 0.82, wander: 0.18])
    }

    // MARK: GKAgentDelegate
    func agentWillUpdate(_ agent: GKAgent) {
        self.agent.position = vector_float2(Float(position.x), Float(position.y))
    }

    func agentDidUpdate(_ agent: GKAgent) {
        let newY = min(maxY, max(minY, CGFloat(self.agent.position.y)))
        position = CGPoint(x: CGFloat(self.agent.position.x), y: newY)
        // Su yüzeyine yaklaşınca dalgaların üstünde görünsün
        zPosition = newY >= waterY - 45 ? ZPos.waterLine + 1 : ZPos.underwater
    }

    override func update(deltaTime dt: TimeInterval, playerPos: CGPoint) {
        fireTimer += dt * fireRateMultiplier
        if fireTimer >= fireInterval {
            fireTimer = 0
            onFire?(position, kind)
        }
    }

    // Eski setBaseY kaldırıldı — agent yönetiyor
}

// MARK: - Level A Enemy  (enemy_Na.png)
// Türüne göre su yüzeyinde (gemi), gökyüzünde (uçak) veya su altında (denizaltı) hareket eder.
final class EnemyLevelA: Enemy {
    var levelIndex: Int = 1
    var enemyType:  LevelEnemyType = .ship

    // Uçak / denizaltı için Y sınırları (GameScene tarafından set edilir)
    var minY:   CGFloat = 0
    var maxY:   CGFloat = 300
    var waterY: CGFloat = 200

    private var driftPhase: CGFloat = .random(in: 0...(2 * .pi))

    static func make(levelIndex: Int) -> EnemyLevelA {
        let type = LevelEnemyType.forIndex(levelIndex)
        let node = EnemyLevelA(kind: .ship)
        node.levelIndex = levelIndex
        node.enemyType  = type
        let enemyTex    = SpriteFactory.levelEnemyTexture(index: levelIndex)
        node.texture    = enemyTex
        // Genişliği sabit tut, yüksekliği orijinal en-boy oranından hesapla
        let eTexSize    = enemyTex.size()
        let eAspect     = eTexSize.width > 0 ? eTexSize.height / eTexSize.width : 1
        node.size       = CGSize(width: GC.levelEnemySize.width,
                                 height: GC.levelEnemySize.width * eAspect)

        switch type {
        case .ship:
            node.zPosition    = ZPos.surface
            node.fireInterval = Double.random(in: 3.2...5.5)
        case .airplane:
            node.zPosition    = ZPos.sky
            node.fireInterval = Double.random(in: 2.8...5.0)
        case .submarine:
            node.zPosition    = ZPos.underwater
            node.fireInterval = Double.random(in: 2.5...4.2)
        }
        node.setupPhysics()
        return node
    }

    override func update(deltaTime dt: TimeInterval, playerPos: CGPoint) {
        switch enemyType {
        case .ship:
            position.x -= (GC.scrollSpeed + GC.shipSpeed) * speedMultiplier * CGFloat(dt)

        case .airplane:
            position.x -= (GC.scrollSpeed + GC.airplaneSpeed) * speedMultiplier * CGFloat(dt)
            driftPhase += CGFloat(dt) * 1.8
            position.y  = min(maxY, max(minY, position.y + sin(driftPhase) * CGFloat(dt) * 14))

        case .submarine:
            position.x -= (GC.scrollSpeed + GC.enemySubSpeed) * speedMultiplier * CGFloat(dt)
            // Oyuncunun Y'sine yavaşça yaklaş
            let dy = playerPos.y - position.y
            position.y  = min(maxY, max(minY, position.y + dy * CGFloat(dt) * 0.65))
            // Su yüzeyine yaklaşınca çizgi üstüne çıksın
            zPosition = position.y >= waterY - 45 ? ZPos.waterLine + 1 : ZPos.underwater
        }
        super.update(deltaTime: dt, playerPos: playerPos)
    }
}

// MARK: - Level Boss  (enemy_Nb.png — bölüm sonu canavarı)
// 15 vuruş alınca ölür. Oyuncunun sağında kalır; her 4 sn'de bir bomba bırakır.
final class EnemyBoss: Enemy {
    var hitPoints: Int = GC.bossRequiredHits
    var levelIndex:  Int = 1
    var bossType:    LevelEnemyType = .ship
    var bombTimer:   TimeInterval = 0
    var onDropBomb:  ((CGPoint) -> Void)?
    private(set) var sceneWidth:  CGFloat = 667
    private(set) var bossWaterY:  CGFloat = 200
    private(set) var sceneHeight: CGFloat = 400
    private var hasEnteredScreen = false
    private var driftPhase: CGFloat = .random(in: 0...(2 * .pi))

    static func make(levelIndex: Int, sceneWidth: CGFloat, sceneHeight: CGFloat, waterY: CGFloat) -> EnemyBoss {
        let type = LevelEnemyType.forIndex(levelIndex)
        let node = EnemyBoss(kind: .ship)
        node.levelIndex   = levelIndex
        node.bossType     = type
        node.sceneWidth   = sceneWidth
        node.sceneHeight  = sceneHeight
        node.bossWaterY   = waterY
        let bossTex       = SpriteFactory.levelBossTexture(index: levelIndex)
        node.texture      = bossTex
        // Genişliği sabit tut, yüksekliği orijinal en-boy oranından hesapla
        let texSize       = bossTex.size()
        let aspectRatio   = texSize.width > 0 ? texSize.height / texSize.width : 1
        node.size         = CGSize(width: GC.bossSize.width,
                                   height: GC.bossSize.width * aspectRatio)
        node.fireInterval = .infinity   // bomba mantığı ayrıca yönetiliyor

        switch type {
        case .ship:      node.zPosition = ZPos.surface + 1
        case .airplane:  node.zPosition = ZPos.sky     + 1
        case .submarine: node.zPosition = ZPos.underwater + 1
        }

        node.setupBossPhysics()
        node.addHPBar()
        node.addBossLabel()
        return node
    }

    private func setupBossPhysics() {
        let body = SKPhysicsBody(rectangleOf:
            CGSize(width: size.width * 0.82, height: size.height * 0.72))
        body.isDynamic = true
        body.affectedByGravity = false
        body.allowsRotation = false
        body.categoryBitMask    = PhysicsCategory.enemy
        body.contactTestBitMask = PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile
        body.collisionBitMask   = PhysicsCategory.none
        physicsBody = body
    }

    private func addHPBar() {
        let barW = size.width * 0.88
        let barY = size.height / 2 + 14

        let bg = SKSpriteNode(color: UIColor(white: 0.15, alpha: 0.85),
                              size: CGSize(width: barW, height: 9))
        bg.position = CGPoint(x: 0, y: barY)
        bg.zPosition = 1
        bg.name = "bossHPBarBg"
        addChild(bg)

        let fill = SKSpriteNode(color: UIColor(red: 1.0, green: 0.18, blue: 0.18, alpha: 1),
                                size: CGSize(width: barW, height: 7))
        fill.anchorPoint = CGPoint(x: 0, y: 0.5)
        fill.position    = CGPoint(x: -barW / 2, y: barY)
        fill.zPosition   = 2
        fill.name = "bossHPBar"
        addChild(fill)
    }

    private func addBossLabel() {
        let lbl = SKLabelNode(fontNamed: "MarkerFelt-Wide")
        lbl.text      = "BOSS"
        lbl.fontSize  = 13
        lbl.fontColor = UIColor(red: 1.0, green: 0.22, blue: 0.22, alpha: 1)
        lbl.position  = CGPoint(x: 0, y: size.height / 2 + 24)
        lbl.zPosition = 2
        addChild(lbl)
    }

    /// HP eksiltilince HP barını güncelle
    func updateHPBar() {
        let fraction = CGFloat(max(0, hitPoints)) / CGFloat(GC.bossRequiredHits)
        if let bar = childNode(withName: "bossHPBar") as? SKSpriteNode {
            bar.xScale = max(0.01, fraction)
        }
        // Renge göre bar rengi (yeşil → sarı → kırmızı)
        if let bar = childNode(withName: "bossHPBar") as? SKSpriteNode {
            if fraction > 0.6 {
                bar.color = UIColor(red: 0.18, green: 0.88, blue: 0.28, alpha: 1)
            } else if fraction > 0.3 {
                bar.color = UIColor(red: 1.0, green: 0.82, blue: 0.18, alpha: 1)
            } else {
                bar.color = UIColor(red: 1.0, green: 0.18, blue: 0.18, alpha: 1)
            }
        }
    }

    override func update(deltaTime dt: TimeInterval, playerPos: CGPoint) {
        // ── X: oyuncunun sağında kal ──────────────────────────────────────
        let targetX  = playerPos.x + 150
        let clampedX = min(sceneWidth - size.width / 2 - 10, max(targetX, 60))
        let dx        = clampedX - position.x
        let moveSpeed: CGFloat = 110
        if abs(dx) > 1 {
            position.x += min(abs(dx), moveSpeed * CGFloat(dt)) * (dx > 0 ? 1 : -1)
        }

        // ── Y: türe göre ──────────────────────────────────────────────────
        switch bossType {
        case .ship:
            // Portrait boss sprites (9b, 10b, 11b: 1984×2154) have ~27% empty
            // transparent space at the bottom. Offset downward to align visual
            // hull with the water line.
            let emptyBottomFraction: CGFloat = size.height > size.width ? 0.27 : 0.0
            position.y = bossWaterY + size.height * (0.32 - emptyBottomFraction)

        case .airplane:
            // Gökyüzünde yüzer — hafif Y salınımı
            driftPhase += CGFloat(dt) * 1.4
            let skyMinY = bossWaterY + size.height + 20
            let skyMaxY = sceneHeight - size.height / 2 - 20
            let midY    = (skyMinY + skyMaxY) / 2
            position.y  = midY + sin(driftPhase) * 28

        case .submarine:
            // Oyuncunun derinliğini takip eder; su yüzeyinin altında kalır
            let subMaxY = bossWaterY - size.height / 2 - 5
            let subMinY = GC.enemySubMinY
            let dy      = playerPos.y - position.y
            position.y  = min(subMaxY, max(subMinY, position.y + dy * CGFloat(dt) * 0.55))
            zPosition   = position.y >= bossWaterY - 45 ? ZPos.waterLine + 2 : ZPos.underwater + 1
        }

        // Boss ekrana girince bomba atmaya başla
        if position.x < sceneWidth + size.width / 2 {
            hasEnteredScreen = true
        }
        guard hasEnteredScreen else { return }

        bombTimer += dt
        if bombTimer >= GC.bossBombInterval {
            bombTimer = 0
            onDropBomb?(position)
        }
    }
}
