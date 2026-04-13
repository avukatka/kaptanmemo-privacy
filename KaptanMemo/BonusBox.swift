import SpriteKit

// MARK: - Bonus Reward Type
enum BonusReward {
    case heart       // +1 can
    case missile     // +25 füze
    case torpedo     // +25 torpido

    /// Kutu hangi kategoriden geldi (texture seçimi için)
    static func random(isPlane: Bool) -> BonusReward {
        let roll = Int.random(in: 0...2)
        switch roll {
        case 0: return .heart
        case 1: return isPlane ? .missile : .torpedo
        default: return isPlane ? .torpedo : .missile
        }
    }
}

// MARK: - Bonus Drop Box
// Düşman öldüğünde spawn olur, aşağı düşer.
// Oyuncu yakalarsa ödül (can / füze / torpido) alır; yere değerse kaybolur.
final class BonusBox: SKSpriteNode {

    let reward: BonusReward
    let isPlane: Bool

    private static let fallSpeed: CGFloat = GC.bonusBoxSpeed

    // MARK: - Factory
    static func make(at position: CGPoint, isPlane: Bool) -> BonusBox {
        let reward  = BonusReward.random(isPlane: isPlane)
        let texture = SpriteFactory.bonusBoxTexture(isPlane: isPlane)
        let node    = BonusBox(texture: texture, color: .clear,
                               size: GC.bonusBoxSize, reward: reward, isPlane: isPlane)
        node.position  = position
        node.zPosition = ZPos.explosion + 2
        node.name      = "bonusBox"
        node.setupPhysics()
        node.startWobble()
        return node
    }

    // MARK: - Init
    init(texture: SKTexture?, color: UIColor, size: CGSize,
         reward: BonusReward = .heart, isPlane: Bool = false) {
        self.reward  = reward
        self.isPlane = isPlane
        super.init(texture: texture, color: color, size: size)
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    // MARK: - Physics (sadece player temasını algılar)
    private func setupPhysics() {
        let body = SKPhysicsBody(rectangleOf: CGSize(width: size.width * 0.9,
                                                      height: size.height * 0.9))
        body.isDynamic        = false
        body.affectedByGravity = false
        body.allowsRotation   = false
        body.categoryBitMask    = PhysicsCategory.bonusBox
        body.contactTestBitMask = PhysicsCategory.player
        body.collisionBitMask   = PhysicsCategory.none
        physicsBody = body
    }

    // MARK: - Visual: sallantı + parıltı
    private func startWobble() {
        run(SKAction.repeatForever(SKAction.sequence([
            SKAction.rotate(toAngle:  0.12, duration: 0.28),
            SKAction.rotate(toAngle: -0.12, duration: 0.28)
        ])), withKey: "wobble")

        run(SKAction.repeatForever(SKAction.sequence([
            SKAction.fadeAlpha(to: 0.78, duration: 0.35),
            SKAction.fadeAlpha(to: 1.0,  duration: 0.35)
        ])), withKey: "glow")
    }

    // MARK: - Update (GameScene her frame çağırır)
    /// true dönerse kutu yere değdi → kaldır
    func update(deltaTime dt: TimeInterval) -> Bool {
        position.y -= BonusBox.fallSpeed * CGFloat(dt)
        return position.y < 5
    }
}
