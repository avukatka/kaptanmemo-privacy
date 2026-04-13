import SpriteKit

// MARK: - Analog Virtual Joystick
final class JoystickNode: SKNode {

    // Joystick bileşenleri
    private let base: SKShapeNode
    private let thumb: SKShapeNode

    private let baseRadius:  CGFloat = 55
    private let thumbRadius: CGFloat = 28

    // Aktif dokunuş (iOS only)
    #if os(iOS)
    private(set) var touchIdentifier: ObjectIdentifier?
    private var touchStart: CGPoint = .zero
    #endif

    // Normalize yön vektörü (-1...1)
    private(set) var direction: CGVector = .zero
    #if os(iOS)
    var isActive: Bool { touchIdentifier != nil }
    #else
    var isActive: Bool { false }
    #endif

    override init() {
        // Base daire (yarı saydam)
        base = SKShapeNode(circleOfRadius: 55)
        base.fillColor   = UIColor(white: 1.0, alpha: 0.15)
        base.strokeColor = UIColor(white: 1.0, alpha: 0.40)
        base.lineWidth   = 2.5

        // Thumb daire
        thumb = SKShapeNode(circleOfRadius: 28)
        thumb.fillColor   = UIColor(white: 1.0, alpha: 0.35)
        thumb.strokeColor = UIColor(white: 1.0, alpha: 0.70)
        thumb.lineWidth   = 2.5

        super.init()

        addChild(base)
        addChild(thumb)

        // Ok işaretleri (yön göstergeleri)
        for (angle, label) in [(90.0, "▲"), (270.0, "▼"), (0.0, "▶"), (180.0, "◀")] {
            let rad = CGFloat(angle) * .pi / 180
            let indicator = SKLabelNode(text: label)
            indicator.fontName = "Arial"
            indicator.fontSize = 10
            indicator.fontColor = UIColor(white: 1.0, alpha: 0.4)
            indicator.verticalAlignmentMode = .center
            indicator.horizontalAlignmentMode = .center
            indicator.position = CGPoint(x: cos(rad) * 48, y: sin(rad) * 48)
            addChild(indicator)
        }
    }

    required init?(coder aDecoder: NSCoder) { fatalError() }

    // MARK: - Touch handling (iOS only — tvOS uses GameControllerManager)
    #if os(iOS)
    func handleTouchBegan(_ touch: UITouch, in node: SKNode) {
        guard touchIdentifier == nil else { return }
        let loc = touch.location(in: node)
        let dist = hypot(loc.x - position.x, loc.y - position.y)
        guard dist < baseRadius + 30 else { return }
        touchIdentifier = ObjectIdentifier(touch)
        touchStart = touch.location(in: node)
    }

    func handleTouchMoved(_ touch: UITouch, in node: SKNode) {
        guard ObjectIdentifier(touch) == touchIdentifier else { return }
        let current = touch.location(in: node)
        let delta = CGVector(dx: current.x - touchStart.x, dy: current.y - touchStart.y)
        let dist = hypot(delta.dx, delta.dy)
        let maxDist = baseRadius
        if dist < maxDist {
            thumb.position = CGPoint(x: delta.dx, y: delta.dy)
            direction = CGVector(dx: delta.dx / maxDist, dy: delta.dy / maxDist)
        } else {
            let norm = CGVector(dx: delta.dx / dist, dy: delta.dy / dist)
            thumb.position = CGPoint(x: norm.dx * maxDist, y: norm.dy * maxDist)
            direction = norm
        }
    }

    func handleTouchEnded(_ touch: UITouch) {
        guard ObjectIdentifier(touch) == touchIdentifier else { return }
        resetThumb()
    }
    #endif  // os(iOS)

    private func resetThumb() {
        #if os(iOS)
        touchIdentifier = nil
        #endif
        direction = .zero
        let returnAction = SKAction.move(to: .zero, duration: 0.08)
        thumb.run(returnAction)
    }
}
