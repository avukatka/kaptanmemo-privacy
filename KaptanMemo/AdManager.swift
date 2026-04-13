import Foundation
import UIKit

#if canImport(GoogleMobileAds) && os(iOS)
import GoogleMobileAds
#endif

final class AdManager: NSObject {
    static let shared = AdManager()

    private enum Keys {
        static let showNextAd = "admanager.showNextAd"   // true = bu seferinde göster
    }

    private override init() {
        super.init()
    }

    // Real AdMob interstitial ad unit for the Try Again flow.
    private let restartInterstitialUnitID = "ca-app-pub-2515688369240386/5303012346"

    #if canImport(GoogleMobileAds) && os(iOS)
    private var interstitial: InterstitialAd?
    private var isStarting = false
    private weak var loadingOverlay: UIView?
    private var pendingCompletion: (() -> Void)?
    #endif

    func startIfPossible() {
        #if canImport(GoogleMobileAds) && os(iOS)
        guard !isStarting else { return }
        isStarting = true
        MobileAds.shared.start { [weak self] _ in
            self?.loadRestartInterstitial()
        }
        #endif
    }

    func loadRestartInterstitial() {
        #if canImport(GoogleMobileAds) && os(iOS)
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let ad = try await InterstitialAd.load(
                    with: self.restartInterstitialUnitID,
                    request: Request()
                )
                ad.fullScreenContentDelegate = self
                self.interstitial = ad
            } catch {
                self.interstitial = nil
            }
        }
        #endif
    }

    func showRestartInterstitial(from presenter: UIViewController?, completion: @escaping () -> Void) {
        guard shouldShowRestartInterstitial else {
            completion()
            return
        }

        #if canImport(GoogleMobileAds) && os(iOS)
        guard let presenter, let interstitial else {
            showLoadingOverlay(on: presenter)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                self?.hideLoadingOverlay()
                completion()
                self?.loadRestartInterstitial()
            }
            return
        }

        showLoadingOverlay(on: presenter)
        pendingCompletion = completion
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.hideLoadingOverlay()
            interstitial.present(from: presenter)
        }
        #else
        completion()
        #endif
    }

    private var shouldShowRestartInterstitial: Bool {
        // Satın alma varsa hiçbir zaman reklam gösterme
        if IAPManager.shared.hasPurchased { return false }
        // Satın alma yoksa her retry'da reklam göster
        return true
    }

    #if canImport(GoogleMobileAds) && os(iOS)
    private func showLoadingOverlay(on presenter: UIViewController?) {
        guard let hostView = presenter?.view else { return }
        hideLoadingOverlay()

        let overlay = UIView(frame: hostView.bounds)
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = UIColor(white: 0.02, alpha: 0.42)

        let panel = UIView()
        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.backgroundColor = UIColor(red: 0.05, green: 0.11, blue: 0.20, alpha: 0.96)
        panel.layer.cornerRadius = 18
        panel.layer.borderColor = UIColor(red: 1.0, green: 0.84, blue: 0.32, alpha: 0.85).cgColor
        panel.layer.borderWidth = 1.5
        overlay.addSubview(panel)

        let spinner = UIActivityIndicatorView(style: .large)
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = UIColor(red: 1.0, green: 0.86, blue: 0.26, alpha: 1)
        spinner.startAnimating()

        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "Loading ad..."
        label.font = UIFont.boldSystemFont(ofSize: 18)
        label.textColor = .white

        panel.addSubview(spinner)
        panel.addSubview(label)

        NSLayoutConstraint.activate([
            panel.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
            panel.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            panel.widthAnchor.constraint(equalToConstant: 240),
            panel.heightAnchor.constraint(equalToConstant: 120),

            spinner.centerXAnchor.constraint(equalTo: panel.centerXAnchor),
            spinner.topAnchor.constraint(equalTo: panel.topAnchor, constant: 22),

            label.centerXAnchor.constraint(equalTo: panel.centerXAnchor),
            label.topAnchor.constraint(equalTo: spinner.bottomAnchor, constant: 16)
        ])

        hostView.addSubview(overlay)
        loadingOverlay = overlay
    }

    private func hideLoadingOverlay() {
        loadingOverlay?.removeFromSuperview()
        loadingOverlay = nil
    }
    #endif
}

#if canImport(GoogleMobileAds) && os(iOS)
extension AdManager: FullScreenContentDelegate {
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        hideLoadingOverlay()
        let completion = pendingCompletion
        pendingCompletion = nil
        interstitial = nil
        loadRestartInterstitial()
        completion?()
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        hideLoadingOverlay()
        let completion = pendingCompletion
        pendingCompletion = nil
        interstitial = nil
        loadRestartInterstitial()
        completion?()
    }
}
#endif
