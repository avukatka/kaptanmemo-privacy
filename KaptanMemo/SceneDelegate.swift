//
//  SceneDelegate.swift
//  KaptanMemo
//
//  Created by Kemal Kaan AYTUĞ on 2.04.2026.
//

import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {

    var window: UIWindow?

    private func forceLandscapeFullScreen(for scene: UIScene) {
        guard let windowScene = scene as? UIWindowScene else { return }

        // Ekranın gerçek landscape boyutunu hesapla
        let screen = windowScene.screen
        let sb = screen.bounds
        let w = max(sb.width, sb.height)
        let h = min(sb.width, sb.height)
        let fullFrame = CGRect(x: 0, y: 0, width: w, height: h)

        // Stage Manager: minimum = maximum = tam ekran → pencere resize edilemiyor
        windowScene.sizeRestrictions?.minimumSize = CGSize(width: w, height: h)
        windowScene.sizeRestrictions?.maximumSize = CGSize(width: w, height: h)

        // Landscape orientation iste (iOS only — tvOS yatay mod kavramı yok)
        #if os(iOS)
        if #available(iOS 16.0, *) {
            let pref = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: .landscape)
            windowScene.requestGeometryUpdate(pref) { _ in }
        }
        #endif

        // Pencere frame'ini doğrudan tam ekrana zorla
        DispatchQueue.main.async {
            self.window?.frame = fullFrame
        }
    }

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let _ = (scene as? UIWindowScene) else { return }
        forceLandscapeFullScreen(for: scene)
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        forceLandscapeFullScreen(for: scene)
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        // Called as the scene is being released by the system.
        // This occurs shortly after the scene enters the background, or when its session is discarded.
        // Release any resources associated with this scene that can be re-created the next time the scene connects.
        // The scene may re-connect later, as its session was not necessarily discarded (see `application:didDiscardSceneSessions` instead).
    }


    func sceneWillResignActive(_ scene: UIScene) {
        // Called when the scene will move from an active state to an inactive state.
        // This may occur due to temporary interruptions (ex. an incoming phone call).
    }

    func sceneWillEnterForeground(_ scene: UIScene) {
        forceLandscapeFullScreen(for: scene)
    }

    func sceneDidEnterBackground(_ scene: UIScene) {
        // Called as the scene transitions from the foreground to the background.
        // Use this method to save data, release shared resources, and store enough scene-specific state information
        // to restore the scene back to its current state.
    }


}
