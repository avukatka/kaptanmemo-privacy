import UIKit

// MARK: - Apple TV (tvOS) Scene Delegate
// KaptanMemo klasöründeki SceneDelegate iOS için derlenmiştir (hariç tutulmuştur).
// Bu dosya yalnızca tvOS Captain Memo hedefi için derlenir.

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        // tvOS'ta UIWindowScene otomatik yönetilir — storyboard'dan yüklenir
        guard let _ = (scene as? UIWindowScene) else { return }
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        // tvOS: ses askıyı kaldır
        SoundManager.shared.setAudioSuspended(false)
    }

    func sceneWillResignActive(_ scene: UIScene) {
        SoundManager.shared.setAudioSuspended(true)
    }

    func sceneDidDisconnect(_ scene: UIScene) {}
    func sceneWillEnterForeground(_ scene: UIScene) {}
    func sceneDidEnterBackground(_ scene: UIScene) {}
}
