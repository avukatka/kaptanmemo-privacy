import SpriteKit

// MARK: - Base Projectile
class Projectile: SKSpriteNode {

    override init(texture: SKTexture?, color: UIColor, size: CGSize) {
        super.init(texture: texture, color: color, size: size)
        name = "projectile"
        zPosition = ZPos.projectile
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }
}

// MARK: - Player Torpedo (yatay, deniz altında)
final class Torpedo: Projectile {

    static func make(at position: CGPoint, facingLeft: Bool = false) -> Torpedo {
        let texture = facingLeft ? SpriteFactory.torpedoLeft() : SpriteFactory.torpedo()
        let node = Torpedo(texture: texture, color: .clear, size: GC.torpedoSize)
        node.position = position
        node.name = "torpedo"
        node.setupPhysics()

        // Yön: sola baktıysa sola, sağa baktıysa sağa
        let dx: CGFloat = facingLeft ? -1200 : 1200
        let moveAction = SKAction.moveBy(x: dx, y: 0, duration: 2.5)
        let remove = SKAction.removeFromParent()
        node.run(SKAction.sequence([moveAction, remove]))

        // Kabarcık trail
        let goingLeft = facingLeft
        node.run(SKAction.repeatForever(
            SKAction.sequence([
                SKAction.run { node.addBubble(facingLeft: goingLeft) },
                SKAction.wait(forDuration: 0.08)
            ])
        ))

        return node
    }

    private func setupPhysics() {
        let body = SKPhysicsBody(rectangleOf: CGSize(width: GC.torpedoSize.width * 0.8, height: GC.torpedoSize.height * 0.6))
        body.isDynamic = true
        body.affectedByGravity = false
        body.allowsRotation = false
        body.categoryBitMask    = PhysicsCategory.playerTorpedo
        body.contactTestBitMask = PhysicsCategory.enemy | PhysicsCategory.obstacle | PhysicsCategory.enemyProjectile | PhysicsCategory.terrain
        body.collisionBitMask   = PhysicsCategory.none
        physicsBody = body
    }

    private func addBubble(facingLeft: Bool) {
        let bubble = SKShapeNode(circleOfRadius: CGFloat.random(in: 2...5))
        bubble.fillColor   = UIColor(red: 0.6, green: 0.9, blue: 1.0, alpha: 0.7)
        bubble.strokeColor = .clear
        // Kabarcık torpil'in arka tarafından çıkar
        let trailX = facingLeft ? GC.torpedoSize.width / 2 : -GC.torpedoSize.width / 2
        bubble.position = CGPoint(x: trailX, y: CGFloat.random(in: -4...4))
        addChild(bubble)
        let moveX: CGFloat = facingLeft ? 10 : -10
        bubble.run(SKAction.sequence([
            SKAction.group([
                SKAction.fadeOut(withDuration: 0.4),
                SKAction.moveBy(x: moveX, y: 5, duration: 0.4)
            ]),
            SKAction.removeFromParent()
        ]))
    }
}

// MARK: - Player Missile (eğrisel yörünge: dikey → yatay)
final class Missile: Projectile {

    // Vy zamanla azalacak, Vx yöne göre +/-
    var vy: CGFloat = GC.missileInitVY
    var vx: CGFloat = GC.missileVX

    static func make(at position: CGPoint, facingLeft: Bool = false) -> Missile {
        let texture = facingLeft ? SpriteFactory.missileLeft() : SpriteFactory.missile()
        let node = Missile(texture: texture, color: .clear, size: GC.missileSize)
        node.position = position
        node.name = "missile"
        if facingLeft { node.vx = -GC.missileVX }
        node.setupPhysics()
        return node
    }

    private func setupPhysics() {
        let body = SKPhysicsBody(rectangleOf: CGSize(width: GC.missileSize.width * 0.55,
                                                     height: GC.missileSize.height * 0.55))
        body.isDynamic = true
        body.affectedByGravity = false
        body.allowsRotation = false
        body.categoryBitMask    = PhysicsCategory.playerMissile
        body.contactTestBitMask = PhysicsCategory.enemy | PhysicsCategory.obstacle | PhysicsCategory.enemyProjectile | PhysicsCategory.terrain
        body.collisionBitMask   = PhysicsCategory.none
        physicsBody = body
    }

    // GameScene.update() her frame bu metodu çağırır
    func updateTrajectory(deltaTime dt: CGFloat) {
        // Dikey hız azalır (yerçekimi kompansasyonu simülasyonu)
        vy -= GC.missileGravityComp * dt
        // Pozisyon güncelle
        position.x += vx * dt
        position.y += vy * dt
        // Görsel açı - hareket yönüne döner
        let angle = atan2(vy, vx)
        zRotation = angle
    }
}

// MARK: - Enemy Depth Charge (gemiden/uçaktan düşer)
final class DepthCharge: Projectile {

    static func make(at position: CGPoint, canFriendlyFire: Bool = false) -> DepthCharge {
        let node = DepthCharge(texture: SpriteFactory.depthCharge(), color: .clear, size: GC.depthChargeSize)
        node.position = position
        node.name = "depthCharge"
        node.setupPhysics(canFriendlyFire: canFriendlyFire)

        // Aşağı düşme + hafif sola kayma
        let fallAction = SKAction.moveBy(x: -30, y: -500, duration: 3.5)
        let remove = SKAction.removeFromParent()
        node.run(SKAction.sequence([fallAction, remove]))

        // Dönerken düşer
        node.run(SKAction.repeatForever(SKAction.rotate(byAngle: .pi * 2, duration: 1.5)))
        if canFriendlyFire {
            node.armFriendlyFire(after: 0.65)
        }

        return node
    }

    private func setupPhysics(canFriendlyFire: Bool) {
        let body = SKPhysicsBody(circleOfRadius: GC.depthChargeSize.width * 0.4)
        body.isDynamic = true
        body.affectedByGravity = false
        body.allowsRotation = false
        body.categoryBitMask    = PhysicsCategory.enemyProjectile
        body.contactTestBitMask = PhysicsCategory.player | PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile | PhysicsCategory.terrain
        if canFriendlyFire {
            body.contactTestBitMask |= PhysicsCategory.enemy
            userData = NSMutableDictionary()
            userData?["friendlyFire"] = true
        }
        body.collisionBitMask   = PhysicsCategory.none
        physicsBody = body
    }

    private func armFriendlyFire(after delay: TimeInterval) {
        userData = userData ?? NSMutableDictionary()
        userData?["friendlyFireArmed"] = false
        run(.sequence([
            .wait(forDuration: delay),
            .run { [weak self] in self?.userData?["friendlyFireArmed"] = true }
        ]))
    }
}

// MARK: - Enemy Torpedo (denizaltıdan atar, sola doğru)
final class EnemyTorpedo: Projectile {

    static func make(at position: CGPoint, canFriendlyFire: Bool = false) -> EnemyTorpedo {
        let node = EnemyTorpedo(texture: SpriteFactory.enemyTorpedo(), color: .clear, size: GC.torpedoSize)
        node.position = position
        node.name = "enemyTorpedo"
        node.setupPhysics(canFriendlyFire: canFriendlyFire)

        let moveAction = SKAction.moveBy(x: -1100, y: 0, duration: 3.5)
        let remove = SKAction.removeFromParent()
        node.run(SKAction.sequence([moveAction, remove]))
        if canFriendlyFire {
            node.armFriendlyFire(after: 0.55)
        }

        return node
    }

    private func setupPhysics(canFriendlyFire: Bool) {
        let body = SKPhysicsBody(rectangleOf: CGSize(width: GC.torpedoSize.width * 0.8, height: GC.torpedoSize.height * 0.6))
        body.isDynamic = true
        body.affectedByGravity = false
        body.allowsRotation = false
        body.categoryBitMask    = PhysicsCategory.enemyProjectile
        body.contactTestBitMask = PhysicsCategory.player | PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile | PhysicsCategory.terrain
        if canFriendlyFire {
            body.contactTestBitMask |= PhysicsCategory.enemy
            userData = NSMutableDictionary()
            userData?["friendlyFire"] = true
        }
        body.collisionBitMask   = PhysicsCategory.none
        physicsBody = body
    }

    private func armFriendlyFire(after delay: TimeInterval) {
        userData = userData ?? NSMutableDictionary()
        userData?["friendlyFireArmed"] = false
        run(.sequence([
            .wait(forDuration: delay),
            .run { [weak self] in self?.userData?["friendlyFireArmed"] = true }
        ]))
    }
}

// MARK: - Boss Bomb (Hedefe yönelik — oyuncunun mevcut konumuna doğru ateşlenir)
// Boss, ateş anında oyuncunun pozisyonunu hedef alır; bomba düz çizgide ilerler.
final class BossBomb: Projectile {

    /// - position : bombanın fırlatıldığı nokta (boss pozisyonu)
    /// - target   : ateş anındaki oyuncu pozisyonu
    static func make(at position: CGPoint, toward target: CGPoint) -> BossBomb {
        let node = BossBomb(texture: SpriteFactory.depthCharge(),
                            color: .clear, size: GC.bossBombSize)
        node.position  = position
        node.name      = "bossBomb"
        node.zPosition = ZPos.underwater + 2
        node.setupBombPhysics()

        // Yön vektörü: boss → oyuncu
        let dx   = target.x - position.x
        let dy   = target.y - position.y
        let dist = max(1, hypot(dx, dy))
        let nx   = dx / dist   // normalize
        let ny   = dy / dist

        // Bombanın görsel dönüşü harekete uygun
        node.zRotation = atan2(ny, nx)

        // Hedefe kadar hız sabit; hedefe ulaşınca da devam eder (ekrana kadar)
        let speed: CGFloat = GC.bossBombSpeed   // Constants'tan
        let extraTravel: CGFloat = 900           // hedef geçildikten sonra da devam
        let totalDist    = dist + extraTravel
        let totalTime    = totalDist / speed
        let moveDx       = nx * totalDist
        let moveDy       = ny * totalDist

        node.run(.sequence([
            .moveBy(x: moveDx, y: moveDy, duration: totalTime),
            .removeFromParent()
        ]), withKey: "bombTravel")

        return node
    }

    private func setupBombPhysics() {
        let body = SKPhysicsBody(
            rectangleOf: CGSize(width: size.width * 0.75, height: size.height * 0.65))
        body.isDynamic = true
        body.affectedByGravity = false
        body.allowsRotation    = false
        body.categoryBitMask    = PhysicsCategory.bossBomb
        body.contactTestBitMask = PhysicsCategory.player
        body.collisionBitMask   = PhysicsCategory.none
        physicsBody = body
    }
}
