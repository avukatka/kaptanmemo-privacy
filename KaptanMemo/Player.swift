import SpriteKit

// MARK: - Player submarine
final class Player: SKSpriteNode {

    private(set) var isInvincible = false
    private var invincibilityTimer: TimeInterval = 0

    // Boundary constraints (set by GameScene)
    var minY: CGFloat = 0
    var maxY: CGFloat = 200
    var minX: CGFloat = 0
    var maxX: CGFloat = 300

    // Yön takibi — ateş yönünü belirler
    private(set) var facingLeft: Bool = false

    static func make() -> Player {
        let node = Player(texture: SpriteFactory.playerSub(), color: .clear, size: GC.playerSize)
        node.name = "player"
        node.zPosition = ZPos.player
        node.setupPhysics()
        return node
    }

    private func setupPhysics() {
        let body = SKPhysicsBody(rectangleOf: CGSize(width: GC.playerSize.width * 0.85,
                                                     height: GC.playerSize.height * 0.75))
        body.isDynamic = true
        body.affectedByGravity = false
        body.allowsRotation = false
        body.categoryBitMask    = PhysicsCategory.player
        body.contactTestBitMask = PhysicsCategory.enemyProjectile | PhysicsCategory.enemy | PhysicsCategory.obstacle | PhysicsCategory.bonusBox | PhysicsCategory.bossBomb
        body.collisionBitMask   = PhysicsCategory.none
        physicsBody = body
    }

    // MARK: - Movement
    func move(direction: CGVector, deltaTime: CGFloat) {
        guard !isInvincible || true else { return }  // her zaman hareket edebilir
        let speed = GC.playerSpeed
        var newPos = CGPoint(
            x: position.x + direction.dx * speed * deltaTime,
            y: position.y + direction.dy * speed * deltaTime
        )
        newPos.x = max(minX, min(maxX, newPos.x))
        newPos.y = max(minY, min(maxY, newPos.y))
        position = newPos

        // Joystick X yönüne göre denizaltı sprite'ını değiştir — dönüş animasyonu
        if direction.dx < -0.1 && !facingLeft {
            facingLeft = true
            if action(forKey: "flip") == nil {
                let newTex = SpriteFactory.playerSubLeft()
                let flip = SKAction.sequence([
                    SKAction.scaleX(to: 0, duration: 0.07),
                    SKAction.run { [weak self] in self?.texture = newTex },
                    SKAction.scaleX(to: 1, duration: 0.07)
                ])
                run(flip, withKey: "flip")
            }
        } else if direction.dx > 0.1 && facingLeft {
            facingLeft = false
            if action(forKey: "flip") == nil {
                let newTex = SpriteFactory.playerSub()
                let flip = SKAction.sequence([
                    SKAction.scaleX(to: 0, duration: 0.07),
                    SKAction.run { [weak self] in self?.texture = newTex },
                    SKAction.scaleX(to: 1, duration: 0.07)
                ])
                run(flip, withKey: "flip")
            }
        }

        // Hafif eğim - hareket yönüne göre (sol baktığında açı ters)
        let tiltAngle = direction.dy * (facingLeft ? -0.12 : 0.12)
        let tiltAction = SKAction.rotate(toAngle: tiltAngle, duration: 0.1)
        run(tiltAction)
    }

    // MARK: - Hit / Invincibility
    func takeHit() {
        guard !isInvincible else { return }
        isInvincible = true
        invincibilityTimer = GC.invincibilityTime
        // Yanıp sönme efekti
        let blink = SKAction.sequence([
            SKAction.fadeAlpha(to: 0.25, duration: 0.12),
            SKAction.fadeAlpha(to: 1.0,  duration: 0.12)
        ])
        run(SKAction.repeat(blink, count: Int(GC.invincibilityTime / 0.24)), withKey: "blink")
    }

    func update(deltaTime dt: TimeInterval) {
        guard isInvincible else { return }
        invincibilityTimer -= dt
        if invincibilityTimer <= 0 {
            isInvincible = false
            removeAction(forKey: "blink")
            alpha = 1.0
        }
    }
}
