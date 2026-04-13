import SpriteKit

// MARK: - Dekoratif Balık (vurulmayan, arka plan canlandırması)
// DecoFishLeft  → soldan çıkıp sağa gider  (fish1-9)
// DecoFishRight → sağdan çıkıp sola gider  (fish11-16)

final class DecoFish: SKSpriteNode {

    enum Direction { case leftToRight, rightToLeft }

    let direction: Direction
    private(set) var hasFled = false

    private init(direction: Direction) {
        self.direction = direction
        super.init(texture: nil, color: .clear, size: .zero)
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    func flee(from dangerPoint: CGPoint, sceneSize: CGSize) {
        guard !hasFled else { return }
        hasFled = true
        removeAllActions()

        // Balığın kendi yüzme yönüne devam et (leftToRight → sağa, rightToLeft → sola)
        let movingRight = (direction == .leftToRight)
        xScale = movingRight ? abs(xScale) : -abs(xScale)

        // Sahne kenarına kalan mesafe
        let escapeX     = movingRight ? sceneSize.width + size.width * 2 : -size.width * 2
        let escapeDistance = abs(escapeX - position.x)

        // Normal hız 45-90 px/s → kaçış hızı x2.5…x3
        let fleeMultiplier = CGFloat.random(in: 2.5...3.0)
        let baseSpeed      = CGFloat.random(in: 45...90)
        let fleeSpeed      = baseSpeed * fleeMultiplier          // ~112-270 px/s
        let duration       = Double(escapeDistance / fleeSpeed)  // süre mesafeye göre

        // Dalga hareketi sürer, hız arttığı için periyot biraz kısalır
        let waveAmp = CGFloat.random(in: 6...14)
        let waveDur = Double.random(in: 0.28...0.45)
        let dx: CGFloat = movingRight ? escapeDistance : -escapeDistance

        run(SKAction.sequence([
            SKAction.group([
                SKAction.moveBy(x: dx, y: 0, duration: duration),
                SKAction.repeatForever(SKAction.sequence([
                    SKAction.moveBy(x: 0, y:  waveAmp, duration: waveDur / 2),
                    SKAction.moveBy(x: 0, y: -waveAmp, duration: waveDur / 2)
                ]))
            ]),
            SKAction.removeFromParent()
        ]))
    }

    // MARK: - Factory

    /// Soldan sağa giden balık (fish1-9)
    static func makeLeft(sceneSize: CGSize, waterY: CGFloat) -> DecoFish {
        let node = DecoFish(direction: .leftToRight)
        node.texture   = SpriteFactory.randomLeftFish()
        node.size      = GC.fishSize
        node.zPosition = ZPos.background + 2   // tamamen dekor katmanı

        // Random Y: su altının alt yarısında yüzüyor
        let yRange = waterY * 0.72
        let spawnY = CGFloat.random(in: waterY * 0.12 ... yRange)
        node.position  = CGPoint(x: -GC.fishSize.width, y: spawnY)
        node.alpha = CGFloat.random(in: 0.72...0.95)

        // Hafif yukarı-aşağı dalga hareketi
        let speed  = CGFloat.random(in: 45...90)
        let dist   = sceneSize.width + GC.fishSize.width * 2
        let dur    = Double(dist / speed)
        let waveAmp: CGFloat = CGFloat.random(in: 8...18)
        let waveDur = Double.random(in: 0.8...1.5)

        node.run(SKAction.sequence([
            SKAction.group([
                SKAction.moveBy(x: dist, y: 0, duration: dur),
                SKAction.repeatForever(SKAction.sequence([
                    SKAction.moveBy(x: 0, y:  waveAmp, duration: waveDur / 2),
                    SKAction.moveBy(x: 0, y: -waveAmp, duration: waveDur / 2)
                ]))
            ]),
            SKAction.removeFromParent()
        ]))
        return node
    }

    /// Sağdan sola giden balık (fish11-16)
    static func makeRight(sceneSize: CGSize, waterY: CGFloat) -> DecoFish {
        let node = DecoFish(direction: .rightToLeft)
        node.texture   = SpriteFactory.randomRightFish()
        node.size      = GC.fishSize
        node.zPosition = ZPos.background + 2

        let yRange = waterY * 0.72
        let spawnY = CGFloat.random(in: waterY * 0.12 ... yRange)
        node.position  = CGPoint(x: sceneSize.width + GC.fishSize.width, y: spawnY)
        node.alpha = CGFloat.random(in: 0.72...0.95)

        let speed  = CGFloat.random(in: 45...90)
        let dist   = sceneSize.width + GC.fishSize.width * 2
        let dur    = Double(dist / speed)
        let waveAmp: CGFloat = CGFloat.random(in: 8...18)
        let waveDur = Double.random(in: 0.8...1.5)

        node.run(SKAction.sequence([
            SKAction.group([
                SKAction.moveBy(x: -dist, y: 0, duration: dur),
                SKAction.repeatForever(SKAction.sequence([
                    SKAction.moveBy(x: 0, y:  waveAmp, duration: waveDur / 2),
                    SKAction.moveBy(x: 0, y: -waveAmp, duration: waveDur / 2)
                ]))
            ]),
            SKAction.removeFromParent()
        ]))
        return node
    }
}
