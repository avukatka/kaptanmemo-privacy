import SpriteKit

// MARK: - Physics Categories
struct PhysicsCategory {
    static let none:            UInt32 = 0
    static let player:          UInt32 = 1 << 0   // 1
    static let enemy:           UInt32 = 1 << 1   // 2
    static let playerTorpedo:   UInt32 = 1 << 2   // 4
    static let playerMissile:   UInt32 = 1 << 3   // 8
    static let enemyProjectile: UInt32 = 1 << 4   // 16
    static let obstacle:        UInt32 = 1 << 5   // 32
    static let terrain:         UInt32 = 1 << 6   // 64
    static let bonusBox:        UInt32 = 1 << 7   // 128
    static let bossBomb:        UInt32 = 1 << 8   // 256
}

// MARK: - Z Positions
struct ZPos {
    static let background:  CGFloat = -10
    static let underwater:  CGFloat =   0
    static let waterLine:   CGFloat =   5
    static let surface:     CGFloat =  10
    static let sky:         CGFloat =  15
    static let projectile:  CGFloat =  20
    static let player:      CGFloat =  25
    static let explosion:   CGFloat =  30
    static let hud:         CGFloat = 100
}

// MARK: - Game Constants
struct GC {
    // Layout ratios
    static let waterRatio:      CGFloat = 0.44   // su yüzeyi konumu (alttan)
    static let skyRatio:        CGFloat = 0.72   // gökyüzü alt sınırı

    // Speeds
    static let scrollSpeed:         CGFloat = 90
    static let playerSpeed:         CGFloat = 190
    static let torpedoSpeed:        CGFloat = 480
    static let missileInitVY:       CGFloat = 420   // başlangıç dikey hız
    static let missileVX:           CGFloat = 330   // yatay hız sabit
    static let missileGravityComp:  CGFloat = 260   // dikey hızın azalma oranı (düzleşme)
    static let depthChargeSpeed:    CGFloat = 130
    static let enemyTorpedoSpeed:   CGFloat = 310
    static let shipSpeed:           CGFloat = 50
    static let airplaneSpeed:       CGFloat = 95
    static let enemySubSpeed:       CGFloat = 70
    static let obstacleSpeed:       CGFloat = 80
    static let enemySubMinY:        CGFloat = 92

    // Scoring
    static let shipPoints      = 100
    static let airplanePoints  =  80
    static let subPoints       = 120
    static let sharkPenalty    = -50
    static let seagullPenalty  = -20
    static let flamingoPenalty = -30
    static let sharkCollisionPenalty = -40

    // Player lives (başlangıç 3, max 10)
    static let startingLives         = 3
    static let maxLives              = 10
    static let invincibilityTime: TimeInterval = 2.5

    // Spawn intervals
    static let enemySpawn:    TimeInterval = 2.4
    static let obstacleSpawn: TimeInterval = 3.5
    static let depthChargeInterval: TimeInterval = 2.2

    // Bonus box
    static let bonusBoxSize    = CGSize(width: 30, height: 30)
    static let bonusBoxSpeed: CGFloat = 110   // düşme hızı (piksel/sn)

    // Boss sistem
    static let bossRequiredHits     = 15
    static let bossKillsToTrigger   = 10
    static let bossBombInterval: TimeInterval = 2.8
    static let bossBombSpeed: CGFloat = 260   // px/s hedefe doğru
    static let bossSize         = CGSize(width: 190, height: 76)
    static let levelEnemySize   = CGSize(width: 140, height: 56)
    static let bossBombSize     = CGSize(width: 34, height: 18)

    // Sizes — sprite aspect ratio'larına göre ayarlandı
    // player_ship  1632×656  → ratio 2.49
    static let playerSize      = CGSize(width: 110, height: 44)
    // battleship   1456×720  → ratio 2.02
    static let shipSize        = CGSize(width: 196, height: 96.25)
    // plane/heli   1376×768  → ratio 1.79
    static let airplaneSize    = CGSize(width: 95,  height: 53)
    // enemy sub    1632×656  → ratio 2.49
    static let enemySubSize    = CGSize(width: 105, height: 42)
    // shark left/right  vurulabilir köpekbalığı — gemi boyutunun 1/2'si
    static let sharkSize       = CGSize(width: 68,  height: 34)
    // dekoratif balık
    static let fishSize        = CGSize(width: 24,  height: 13)
    static let seagullSize     = CGSize(width: 34,  height: 23)
    static let flamingoSize    = CGSize(width: 78,  height: 40)
    // silahlar
    static let torpedoSize     = CGSize(width: 50,  height: 17)
    static let missileSize     = CGSize(width: 54,  height: 18)
    static let depthChargeSize = CGSize(width: 22,  height: 26)
    static let explosionSize   = CGSize(width: 90,  height: 90)
}

// MARK: - Enums
enum EnemyKind: CaseIterable {
    case ship, airplane, airplane1, airplane2, airplane3, enemySub

    /// Uçak türleri (depth charge atar, gökyüzünde uçar)
    var isAirborne: Bool {
        switch self {
        case .airplane, .airplane1, .airplane2, .airplane3: return true
        default: return false
        }
    }
}

// Na / Nb sprite'larının türü — pozisyon, hareket ve ateş davranışını belirler
enum LevelEnemyType {
    case ship       // su yüzeyinde
    case airplane   // gökyüzünde
    case submarine  // su altında

    /// İndekse göre tür belirle
    static func forIndex(_ n: Int) -> LevelEnemyType {
        switch n {
        case 1, 2, 6, 7, 8, 9, 10, 11:   return .ship
        case 3, 4, 5, 12, 13, 15, 16, 17: return .airplane
        case 14:                            return .submarine
        default:                            return .ship
        }
    }
}

enum ObstacleKind: CaseIterable {
    case sharkLeft, sharkRight, seagull, flamingo, flamingoRight
}

enum GameState {
    case playing, paused, gameOver
}
