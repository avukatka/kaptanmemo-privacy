import UIKit

// MARK: - Haptic Feedback Manager
// Haptic API yalnızca iOS'ta mevcut; tvOS'ta tüm metodlar boş (no-op) olarak derlenir.
final class HapticManager {
    static let shared = HapticManager()
    private init() {}

    #if os(iOS)
    private let light        = UIImpactFeedbackGenerator(style: .light)
    private let medium       = UIImpactFeedbackGenerator(style: .medium)
    private let heavy        = UIImpactFeedbackGenerator(style: .heavy)
    private let notification = UINotificationFeedbackGenerator()
    #endif

    func prepare() {
        #if os(iOS)
        light.prepare(); medium.prepare(); heavy.prepare(); notification.prepare()
        #endif
    }

    func tapButton() {
        #if os(iOS)
        light.impactOccurred()
        #endif
    }

    func fireWeapon() {
        #if os(iOS)
        medium.impactOccurred()
        #endif
    }

    func explosion() {
        #if os(iOS)
        heavy.impactOccurred()
        #endif
    }

    func playerHit() {
        #if os(iOS)
        heavy.impactOccurred(intensity: 1.0)
        #endif
    }

    func levelUp() {
        #if os(iOS)
        notification.notificationOccurred(.success)
        #endif
    }

    func bonusCollect() {
        #if os(iOS)
        notification.notificationOccurred(.success)
        #endif
    }

    func noAmmo() {
        #if os(iOS)
        notification.notificationOccurred(.warning)
        #endif
    }

    func gameOver() {
        #if os(iOS)
        notification.notificationOccurred(.error)
        #endif
    }
}
