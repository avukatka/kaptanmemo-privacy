import SpriteKit

// MARK: - Base Obstacle (köpekbalığı, martı, flamingo)
class Obstacle: SKSpriteNode {
    let kind: ObstacleKind
    var speedMultiplier: CGFloat = 1.0
    var penalty: Int {
        switch kind {
        case .sharkLeft, .sharkRight:
            return GC.sharkPenalty
        case .seagull:
            return GC.seagullPenalty
        case .flamingo, .flamingoRight:
            return GC.flamingoPenalty
        }
    }

    init(kind: ObstacleKind) {
        self.kind = kind
        super.init(texture: nil, color: .clear, size: .zero)
        self.name = "obstacle"
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    func setupPhysics() {
        let body = SKPhysicsBody(rectangleOf: CGSize(width: size.width * 0.75, height: size.height * 0.65))
        body.isDynamic = true
        body.affectedByGravity = false
        body.allowsRotation = false
        body.categoryBitMask    = PhysicsCategory.obstacle
        body.contactTestBitMask = PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile | PhysicsCategory.player
        body.collisionBitMask   = PhysicsCategory.none
        physicsBody = body
    }

    func update(deltaTime dt: TimeInterval) { }
}

// MARK: - SharkRight (sağdan gelip sola gider — standart yön)
final class SharkRight: Obstacle {
    private var wavePhase: CGFloat = 0

    static func make() -> SharkRight {
        let node = SharkRight(kind: .sharkRight)
        node.texture = SpriteFactory.sharkRight()
        node.size    = GC.sharkSize
        node.zPosition = ZPos.underwater
        node.setupPhysics()
        return node
    }

    override func update(deltaTime dt: TimeInterval) {
        position.x -= (GC.scrollSpeed + GC.obstacleSpeed) * speedMultiplier * CGFloat(dt)
        wavePhase  += CGFloat(dt) * 1.5
        position.y += sin(wavePhase) * 16 * CGFloat(dt)
    }
}

// MARK: - SharkLeft (soldan gelip sağa gider — ters yön)
final class SharkLeft: Obstacle {
    private var wavePhase: CGFloat = 0

    static func make() -> SharkLeft {
        let node = SharkLeft(kind: .sharkLeft)
        node.texture = SpriteFactory.sharkLeft()
        node.size    = GC.sharkSize
        node.zPosition = ZPos.underwater
        node.setupPhysics()
        return node
    }

    override func update(deltaTime dt: TimeInterval) {
        position.x += (GC.scrollSpeed + GC.obstacleSpeed) * speedMultiplier * CGFloat(dt)  // sağa
        wavePhase  += CGFloat(dt) * 1.5
        position.y += sin(wavePhase) * 16 * CGFloat(dt)
    }
}

// MARK: - Seagull (gökyüzünde uçar, zigzag)
final class Seagull: Obstacle {
    private var zigzagPhase: CGFloat = 0

    static func make() -> Seagull {
        let node = Seagull(kind: .seagull)
        let frames = SpriteFactory.seagullFrames()
        node.texture = frames.first ?? SpriteFactory.seagull()
        node.size = GC.seagullSize
        node.zPosition = ZPos.sky
        node.setupPhysics()
        if !frames.isEmpty {
            let flap = SKAction.animate(with: frames, timePerFrame: 0.08, resize: false, restore: false)
            node.run(.repeatForever(flap), withKey: "seagullFlap")
        }
        return node
    }

    override func update(deltaTime dt: TimeInterval) {
        position.x -= (GC.scrollSpeed + GC.obstacleSpeed * 0.55) * speedMultiplier * CGFloat(dt)
        zigzagPhase += CGFloat(dt) * 3
        position.y += sin(zigzagPhase) * 30 * CGFloat(dt)
    }
}

// MARK: - Flamingo (yüzeyde + biraz havada, yavaş süzülür)
final class Flamingo: Obstacle {
    private var bobPhase: CGFloat = 0

    static func make() -> Flamingo {
        let node = Flamingo(kind: .flamingo)
        let frames = SpriteFactory.flamingoFrames()
        node.texture = frames.first
        node.size = GC.flamingoSize
        node.zPosition = ZPos.sky
        node.setupPhysics()
        if !frames.isEmpty {
            let flap = SKAction.animate(with: frames, timePerFrame: 0.09, resize: false, restore: false)
            node.run(.repeatForever(flap), withKey: "flamingoFlap")
        }
        return node
    }

    override func update(deltaTime dt: TimeInterval) {
        position.x -= (GC.scrollSpeed + GC.obstacleSpeed * 0.7) * speedMultiplier * CGFloat(dt)
        bobPhase += CGFloat(dt) * 2
        // Yavaşça sallanır
        position.y += sin(bobPhase) * 12 * CGFloat(dt)
        // Hafif dönüş efekti
        zRotation = sin(bobPhase * 0.5) * 0.08
    }
}

// MARK: - FlamingoRight (soldan girer, sağa uçar)
final class FlamingoRight: Obstacle {
    private var bobPhase: CGFloat = 0

    static func make() -> FlamingoRight {
        let node = FlamingoRight(kind: .flamingoRight)
        let frames = SpriteFactory.flamingoRightFrames()
        node.texture = frames.first ?? SpriteFactory.flamingoRight()
        node.size = GC.flamingoSize
        node.zPosition = ZPos.sky
        node.setupPhysics()
        if !frames.isEmpty {
            let flap = SKAction.animate(with: frames, timePerFrame: 0.09, resize: false, restore: false)
            node.run(.repeatForever(flap), withKey: "flamingoRightFlap")
        }
        return node
    }

    override func update(deltaTime dt: TimeInterval) {
        position.x += (GC.scrollSpeed + GC.obstacleSpeed * 0.7) * speedMultiplier * CGFloat(dt)
        bobPhase += CGFloat(dt) * 2
        position.y += sin(bobPhase) * 12 * CGFloat(dt)
        zRotation = -sin(bobPhase * 0.5) * 0.08
    }
}
