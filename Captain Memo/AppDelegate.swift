import UIKit

// MARK: - Apple TV (tvOS) App Entry Point
// KaptanMemo klasöründeki AppDelegate iOS için derlenmiştir (hariç tutulmuştur).
// Bu dosya yalnızca tvOS Captain Memo hedefi için derlenir.

@main
class AppDelegate: UIResponder, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        // tvOS: reklamlar ve ATT yoktur — AdManager zaten #if os(iOS) ile korunuyor
        // IAP (StoreKit 2) tvOS'ta desteklenir — IAPManager otomatik çalışır
        return true
    }

    // MARK: UISceneSession Lifecycle
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        return UISceneConfiguration(
            name: "Default Configuration",
            sessionRole: connectingSceneSession.role)
    }

    func application(
        _ application: UIApplication,
        didDiscardSceneSessions sceneSessions: Set<UISceneSession>
    ) {}
}
