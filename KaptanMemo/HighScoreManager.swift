import Foundation

// MARK: - High Score — UserDefaults + iCloud Key-Value Storage
// Xcode'da Target → Signing & Capabilities → + iCloud → "Key-value storage" seçili olmalı.
struct HighScoreManager {
    private static let key = "highScore"

    /// En yüksek skoru kaydet (UserDefaults + iCloud)
    static func save(_ score: Int) {
        let local = UserDefaults.standard.integer(forKey: key)
        if score > local {
            UserDefaults.standard.set(score, forKey: key)
        }
        let store = NSUbiquitousKeyValueStore.default
        let cloud = Int(store.longLong(forKey: key))
        if score > cloud {
            store.set(Int64(score), forKey: key)
            store.synchronize()
        }
    }

    /// En yüksek skoru oku (local ile iCloud arasındaki büyüğü)
    static func get() -> Int {
        let local = UserDefaults.standard.integer(forKey: key)
        let cloud = Int(NSUbiquitousKeyValueStore.default.longLong(forKey: key))
        let best  = max(local, cloud)
        if best > local { UserDefaults.standard.set(best, forKey: key) }
        return best
    }

    /// AppDelegate.didFinishLaunchingWithOptions içinde çağır
    static func startObservingCloudChanges() {
        NSUbiquitousKeyValueStore.default.synchronize()
        NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
            object: NSUbiquitousKeyValueStore.default,
            queue: .main
        ) { _ in
            let cloud = Int(NSUbiquitousKeyValueStore.default.longLong(forKey: key))
            let local = UserDefaults.standard.integer(forKey: key)
            if cloud > local {
                UserDefaults.standard.set(cloud, forKey: key)
            }
        }
    }
}
