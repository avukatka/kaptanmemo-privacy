import GameplayKit

// MARK: - Playing State
final class PlayingState: GKState {
    unowned let scene: GameScene
    init(_ scene: GameScene) { self.scene = scene; super.init() }

    override func isValidNextState(_ stateClass: AnyClass) -> Bool {
        stateClass == PausedState.self || stateClass == GameOverState.self
    }

    override func didEnter(from previousState: GKState?) {
        scene.physicsWorld.speed = 1.0
        scene.isPaused = false
    }
}

// MARK: - Paused State (ileride pause butonu için hazır)
final class PausedState: GKState {
    unowned let scene: GameScene
    init(_ scene: GameScene) { self.scene = scene; super.init() }

    override func isValidNextState(_ stateClass: AnyClass) -> Bool {
        stateClass == PlayingState.self
    }

    override func didEnter(from previousState: GKState?) {
        scene.physicsWorld.speed = 0
        scene.isPaused = true
    }

    override func willExit(to nextState: GKState) {
        scene.physicsWorld.speed = 1.0
        scene.isPaused = false
    }
}

// MARK: - Game Over State (terminal - geri dönülemez)
final class GameOverState: GKState {
    unowned let scene: GameScene
    init(_ scene: GameScene) { self.scene = scene; super.init() }

    override func isValidNextState(_ stateClass: AnyClass) -> Bool { false }

    override func didEnter(from previousState: GKState?) {
        scene.triggerGameOver()
    }
}
