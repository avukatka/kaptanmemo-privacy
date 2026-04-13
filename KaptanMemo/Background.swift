import SpriteKit

// MARK: - Scrolling background (sky + ocean + water line + clouds + seabed)
final class Background: SKNode {

    private var sceneSize: CGSize = .zero
    private var waterY: CGFloat = 0

    // Sky tiles
    private var skyTiles: [SKSpriteNode] = []
    // Ocean tiles
    private var oceanTiles: [SKSpriteNode] = []
    // Cloud group
    private var clouds: [SKSpriteNode] = []
    // Wave nodes
    private var waveNode: SKShapeNode?
    // Seabed decorations
    private var seabedItems: [SKNode] = []
    // Tropical islands
    private var islands: [SKCropNode] = []
    // Surface wave caps
    private var surfaceRipples: [SKShapeNode] = []

    func setup(sceneSize sz: CGSize, waterY wy: CGFloat) {
        sceneSize = sz
        waterY = wy
        buildSky()
        buildOcean()
        buildWaterLine()
        buildClouds()
        buildIslands()
        buildSurfaceRipples()
        buildSeabed()
    }

    // MARK: - Sky
    private func buildSky() {
        let skyH = sceneSize.height - waterY
        let skyColors = [
            UIColor(red: 0.83, green: 0.93, blue: 1.00, alpha: 1).cgColor,
            UIColor(red: 0.64, green: 0.86, blue: 1.00, alpha: 1).cgColor,
            UIColor(red: 0.47, green: 0.77, blue: 0.97, alpha: 1).cgColor,
            UIColor(red: 0.36, green: 0.70, blue: 0.93, alpha: 1).cgColor
        ]
        for i in 0..<3 {
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: sceneSize.width, height: skyH))
            let img = renderer.image { context in
                let cgContext = context.cgContext
                let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                          colors: skyColors as CFArray,
                                          locations: [0.0, 0.32, 0.68, 1.0])!
                cgContext.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: sceneSize.width * 0.5, y: skyH),
                    end: CGPoint(x: sceneSize.width * 0.5, y: 0),
                    options: []
                )
            }
            let tile = SKSpriteNode(texture: SKTexture(image: img))
            tile.size = CGSize(width: sceneSize.width, height: skyH)
            tile.anchorPoint = CGPoint(x: 0, y: 0)
            tile.position = CGPoint(x: CGFloat(i) * sceneSize.width, y: waterY)
            tile.zPosition = ZPos.background
            addChild(tile)
            skyTiles.append(tile)
        }
    }

    // MARK: - Ocean
    private func buildOcean() {
        let oceanColors = [
            UIColor(red: 0.22, green: 0.63, blue: 0.86, alpha: 1).cgColor,
            UIColor(red: 0.09, green: 0.40, blue: 0.70, alpha: 1).cgColor,
            UIColor(red: 0.05, green: 0.25, blue: 0.56, alpha: 1).cgColor,
            UIColor(red: 0.03, green: 0.15, blue: 0.40, alpha: 1).cgColor
        ]
        for i in 0..<3 {
            let renderer = UIGraphicsImageRenderer(size: CGSize(width: sceneSize.width, height: waterY))
            let img = renderer.image { context in
                let cgContext = context.cgContext
                let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                          colors: oceanColors as CFArray,
                                          locations: [0.0, 0.22, 0.58, 1.0])!
                cgContext.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: sceneSize.width * 0.5, y: waterY),
                    end: CGPoint(x: sceneSize.width * 0.5, y: 0),
                    options: []
                )

                let shimmer = UIColor(red: 0.86, green: 0.98, blue: 1.0, alpha: 0.08)
                shimmer.setFill()
                UIBezierPath(rect: CGRect(x: 0, y: waterY * 0.78, width: sceneSize.width, height: waterY * 0.08)).fill()
            }
            let tile = SKSpriteNode(texture: SKTexture(image: img),
                                    size: CGSize(width: sceneSize.width, height: waterY))
            tile.anchorPoint = CGPoint(x: 0, y: 0)
            tile.position = CGPoint(x: CGFloat(i) * sceneSize.width, y: 0)
            tile.zPosition = ZPos.background - 1
            addChild(tile)
            oceanTiles.append(tile)
        }
    }

    // MARK: - Water Line
    private func buildWaterLine() {
        let waveH: CGFloat = 22
        let path = CGMutablePath()
        path.move(to: CGPoint(x: 0, y: 0))
        // Dalgalı su yüzeyi
        let steps = 40
        let stepW = sceneSize.width * 2 / CGFloat(steps)
        for i in 0...steps {
            let x = CGFloat(i) * stepW
            let y = sin(CGFloat(i) * .pi / 4) * waveH * 0.42
            path.addLine(to: CGPoint(x: x, y: y))
        }
        path.addLine(to: CGPoint(x: sceneSize.width * 2, y: -waveH))
        path.addLine(to: CGPoint(x: 0, y: -waveH))
        path.closeSubpath()

        let wave = SKShapeNode(path: path)
        wave.fillColor = UIColor(red: 0.18, green: 0.58, blue: 0.92, alpha: 0.82)
        wave.strokeColor = UIColor(red: 0.92, green: 0.98, blue: 1.0, alpha: 0.95)
        wave.lineWidth = 3.2
        wave.position = CGPoint(x: 0, y: waterY - waveH / 2)
        wave.zPosition = ZPos.waterLine
        addChild(wave)
        waveNode = wave

        // Sonsuz dalga hareketi
        let move = SKAction.moveBy(x: -sceneSize.width, y: 0, duration: 4.0)
        let reset = SKAction.moveBy(x: sceneSize.width, y: 0, duration: 0)
        wave.run(SKAction.repeatForever(SKAction.sequence([move, reset])))

        // Foam strip
        let foam = SKSpriteNode(color: UIColor(red: 0.94, green: 0.99, blue: 1.0, alpha: 0.8),
                                size: CGSize(width: sceneSize.width, height: 6))
        foam.anchorPoint = CGPoint(x: 0, y: 0.5)
        foam.position = CGPoint(x: 0, y: waterY + 3)
        foam.zPosition = ZPos.waterLine + 1
        addChild(foam)

        let horizon = SKSpriteNode(color: UIColor(red: 0.96, green: 0.99, blue: 1.0, alpha: 0.95),
                                   size: CGSize(width: sceneSize.width, height: 2))
        horizon.anchorPoint = CGPoint(x: 0, y: 0.5)
        horizon.position = CGPoint(x: 0, y: waterY + 8)
        horizon.zPosition = ZPos.waterLine + 2
        addChild(horizon)
    }

    // MARK: - Clouds
    private func buildClouds() {
        for _ in 0..<5 {
            spawnCloud(fromRight: false)
        }
    }

    private func spawnCloud(fromRight: Bool) {
        let cloudNode = makeCloud()
        let x = fromRight ? sceneSize.width + 80 : CGFloat.random(in: -80...sceneSize.width + 80)
        let y = CGFloat.random(in: waterY + 40...sceneSize.height - 20)
        cloudNode.position = CGPoint(x: x, y: y)
        cloudNode.zPosition = ZPos.sky - 2
        addChild(cloudNode)
        clouds.append(cloudNode)
    }

    private func makeCloud() -> SKSpriteNode {
        let texture = SpriteFactory.randomCloud()
        let texSize = texture.size()
        let width = CGFloat.random(in: 90...180)
        let height = max(28, width * (texSize.height / max(texSize.width, 1)))
        let node = SKSpriteNode(texture: texture, size: CGSize(width: width, height: height))
        node.alpha = CGFloat.random(in: 0.78...0.97)
        return node
    }

    // MARK: - Tropical islands
    private func buildIslands() {
        for _ in 0..<2 {
            spawnIsland(fromRight: false)
        }
    }

    private func spawnIsland(fromRight: Bool) {
        let island = makeIsland()
        let x = fromRight ? sceneSize.width + CGFloat.random(in: 120...260) : CGFloat.random(in: 80...sceneSize.width + 220)
        let islandHeight = island.size.height

        let crop = SKCropNode()
        crop.position = CGPoint(x: x, y: 0)
        crop.zPosition = ZPos.background + 0.5

        let mask = SKSpriteNode(color: .white, size: CGSize(width: island.size.width + 80, height: sceneSize.height - waterY + 120))
        mask.anchorPoint = CGPoint(x: 0.5, y: 0)
        mask.position = CGPoint(x: 0, y: waterY)
        crop.maskNode = mask

        island.position = CGPoint(x: 0, y: waterY + islandHeight * CGFloat.random(in: 0.14...0.20))
        crop.addChild(island)
        addChild(crop)
        islands.append(crop)
    }

    private func makeIsland() -> SKSpriteNode {
        let texture = SpriteFactory.randomIsland()
        let texSize = texture.size()
        let width = CGFloat.random(in: 180...300)
        let height = max(50, width * (texSize.height / max(texSize.width, 1)))
        return SKSpriteNode(texture: texture, size: CGSize(width: width, height: height))
    }

    // MARK: - Surface ripples
    private func buildSurfaceRipples() {
        for i in 0..<3 {
            spawnSurfaceRipple(fromRight: false, offset: CGFloat(i) * sceneSize.width / 4)
        }
    }

    private func spawnSurfaceRipple(fromRight: Bool, offset: CGFloat = 0) {
        let ripple = makeSurfaceRipple()
        let startX = fromRight ? sceneSize.width + 80 + offset : CGFloat.random(in: 0...sceneSize.width) + offset
        ripple.position = CGPoint(x: startX, y: waterY + CGFloat.random(in: 6...18))
        ripple.zPosition = ZPos.waterLine + 1.5
        addChild(ripple)
        surfaceRipples.append(ripple)
    }

    private func makeSurfaceRipple() -> SKShapeNode {
        let w = CGFloat.random(in: 50...110)
        let path = CGMutablePath()
        path.move(to: CGPoint(x: -w / 2, y: 0))
        path.addQuadCurve(to: CGPoint(x: 0, y: 4), control: CGPoint(x: -w * 0.22, y: 7))
        path.addQuadCurve(to: CGPoint(x: w / 2, y: 0), control: CGPoint(x: w * 0.22, y: 7))
        let ripple = SKShapeNode(path: path)
        ripple.strokeColor = UIColor(red: 0.95, green: 0.99, blue: 1.0, alpha: CGFloat.random(in: 0.30...0.65))
        ripple.lineWidth = CGFloat.random(in: 1.5...2.8)
        return ripple
    }

    // MARK: - Seabed decorations
    private func buildSeabed() {
        for _ in 0..<9 {
            spawnSeabedItem(fromRight: false)
        }
    }

    private func spawnSeabedItem(fromRight: Bool) {
        let item = makeSeabedItem()
        let x = fromRight ? sceneSize.width + CGFloat.random(in: 50...180) : CGFloat.random(in: 0...sceneSize.width + 220)
        let y = CGFloat.random(in: 4...16)
        item.position = CGPoint(x: x, y: y)
        item.zPosition = ZPos.background + 1
        addChild(item)
        seabedItems.append(item)
    }

    private func makeSeabedItem() -> SKNode {
        let strip = SKNode()
        let segmentCount = Int.random(in: 6...11)
        var cursorX: CGFloat = 0

        for _ in 0..<segmentCount {
            let isRock = Int.random(in: 0..<100) < 68
            let texture = isRock ? SpriteFactory.randomRock() : SpriteFactory.randomSeaweed()
            let texSize = texture.size()
            let width = isRock ? CGFloat.random(in: 30...58) : CGFloat.random(in: 20...42)
            let height = max(isRock ? 18 : 22, width * (texSize.height / max(texSize.width, 1)))
            let sprite = SKSpriteNode(texture: texture, size: CGSize(width: width, height: height))
            sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
            sprite.position = CGPoint(x: cursorX, y: CGFloat.random(in: 0...6))
            if isRock {
                let body = SKPhysicsBody(rectangleOf: CGSize(width: width * 0.78, height: height * 0.72),
                                         center: CGPoint(x: 0, y: height * 0.36))
                body.isDynamic = false
                body.affectedByGravity = false
                body.categoryBitMask = PhysicsCategory.terrain
                body.contactTestBitMask = PhysicsCategory.player | PhysicsCategory.playerTorpedo | PhysicsCategory.playerMissile | PhysicsCategory.enemyProjectile
                body.collisionBitMask = PhysicsCategory.none
                sprite.physicsBody = body
                sprite.name = "terrainRock"
            } else {
                sprite.alpha = CGFloat.random(in: 0.82...0.98)
            }
            strip.addChild(sprite)
            cursorX += width + CGFloat.random(in: isRock ? 16...46 : 10...24)
        }

        return strip
    }

    // MARK: - Update (scroll everything)
    func update(deltaTime dt: TimeInterval) {
        let dx = CGFloat(dt) * GC.scrollSpeed

        // Scroll clouds
        for (i, cloud) in clouds.enumerated().reversed() {
            cloud.position.x -= dx * 0.4
            if cloud.position.x < -200 {
                cloud.removeFromParent()
                clouds.remove(at: i)
                spawnCloud(fromRight: true)
            }
        }

        for (i, island) in islands.enumerated().reversed() {
            island.position.x -= dx * 0.22
            if island.position.x < -260 {
                island.removeFromParent()
                islands.remove(at: i)
                spawnIsland(fromRight: true)
            }
        }

        for (i, ripple) in surfaceRipples.enumerated().reversed() {
            ripple.position.x -= dx * 1.15
            if ripple.position.x < -140 {
                ripple.removeFromParent()
                surfaceRipples.remove(at: i)
                spawnSurfaceRipple(fromRight: true)
            }
        }

        // Scroll seabed items
        for (i, item) in seabedItems.enumerated().reversed() {
            item.position.x -= dx
            if item.position.x < -360 {
                item.removeFromParent()
                seabedItems.remove(at: i)
                spawnSeabedItem(fromRight: true)
            }
        }
    }
}
