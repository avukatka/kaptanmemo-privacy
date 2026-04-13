import Foundation
import UIKit
#if os(iOS)
import AppTrackingTransparency
#endif

#if canImport(UserMessagingPlatform) && os(iOS)
import UserMessagingPlatform
#endif

final class PrivacyConsentManager {
    static let shared = PrivacyConsentManager()

    private enum Keys {
        static let startupNoticeAccepted = "privacy.startupNoticeAccepted"
    }

    private init() {}

    var hasAcceptedStartupNotice: Bool {
        UserDefaults.standard.bool(forKey: Keys.startupNoticeAccepted)
    }

    func presentStartupFlowIfNeeded(from presenter: UIViewController, completion: @escaping () -> Void) {
        SoundManager.shared.setAudioSuspended(true)
        if hasAcceptedStartupNotice {
            requestPlatformConsentIfNeeded(from: presenter, completion: completion)
            return
        }

        let notice = PrivacyNoticeViewController()
        notice.modalPresentationStyle = .overFullScreen
        notice.onAccept = { [weak self, weak presenter, weak notice] in
            notice?.dismiss(animated: true) {
                guard let self, let presenter else { return }
                UserDefaults.standard.set(true, forKey: Keys.startupNoticeAccepted)
                self.requestPlatformConsentIfNeeded(from: presenter, completion: completion)
            }
        }
        presenter.present(notice, animated: true)
    }

    func requestPlatformConsentIfNeeded(from presenter: UIViewController, completion: @escaping () -> Void) {
        SoundManager.shared.setAudioSuspended(true)
        var didFinish = false
        let finishOnce = {
            guard !didFinish else { return }
            didFinish = true
            DispatchQueue.main.async {
                completion()
            }
        }
        #if canImport(UserMessagingPlatform) && os(iOS)
        let parameters = RequestParameters()
        ConsentInformation.shared.requestConsentInfoUpdate(with: parameters) { [weak self, weak presenter] error in
            guard let self, let presenter else {
                finishOnce()
                return
            }

            Task { @MainActor in
                do {
                    try await ConsentForm.loadAndPresentIfRequired(from: presenter)
                } catch {
                    // Fall through to ATT and app flow using the last known consent state.
                }

                self.requestTrackingIfNeeded {
                    finishOnce()
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            finishOnce()
        }
        #else
        requestTrackingIfNeeded(completion: finishOnce)
        #endif
    }

    func updatePrivacyButton(_ button: UIButton) {
        #if canImport(UserMessagingPlatform) && os(iOS)
        let required = ConsentInformation.shared.privacyOptionsRequirementStatus == .required
        button.isHidden = !required
        button.isEnabled = required
        #else
        button.isHidden = true
        button.isEnabled = false
        #endif
    }

    func presentPrivacyOptions(from presenter: UIViewController) {
        #if canImport(UserMessagingPlatform) && os(iOS)
        Task { @MainActor in
            do {
                try await ConsentForm.presentPrivacyOptionsForm(from: presenter)
            } catch {
                let alert = UIAlertController(
                    title: "Privacy Options",
                    message: "Privacy options are not available right now. Please try again shortly.",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                presenter.present(alert, animated: true)
            }
        }
        #endif
    }

    private func requestTrackingIfNeeded(completion: @escaping () -> Void) {
        #if os(iOS)
        guard #available(iOS 14, *) else {
            completion()
            return
        }

        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else {
            completion()
            return
        }

        ATTrackingManager.requestTrackingAuthorization { _ in
            DispatchQueue.main.async {
                completion()
            }
        }
        #else
        completion()
        #endif
    }
}

final class PrivacyNoticeViewController: UIViewController {
    var onAccept: (() -> Void)?

    private let policyCheckbox = ConsentCheckboxButton(title: "I have read and accept the Privacy Policy (avukatka.github.io/kaptanmemo-privacy).")
    private let adsCheckbox = ConsentCheckboxButton(title: "I allow the app to open ad, measurement, and device permission preference screens.")
    private let continueButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        buildUI()
        refreshButtonState()
    }

    private func buildUI() {
        view.backgroundColor = UIColor(white: 0.0, alpha: 0.72)

        let card = UIView()
        card.translatesAutoresizingMaskIntoConstraints = false
        card.backgroundColor = UIColor(red: 0.05, green: 0.09, blue: 0.16, alpha: 0.97)
        card.layer.cornerRadius = 22
        card.layer.borderWidth = 1.5
        card.layer.borderColor = UIColor(red: 0.96, green: 0.84, blue: 0.28, alpha: 0.88).cgColor
        view.addSubview(card)

        let title = UILabel()
        title.translatesAutoresizingMaskIntoConstraints = false
        title.text = "Privacy and Ad Permissions"
        title.font = UIFont.boldSystemFont(ofSize: 24)
        title.textColor = UIColor(red: 1.0, green: 0.93, blue: 0.40, alpha: 1)
        title.numberOfLines = 0

        let body = UILabel()
        body.translatesAutoresizingMaskIntoConstraints = false
        body.text = "Kaptan Memo may show ads and use certain device data for ad measurement. Before continuing, please review the privacy summary and approve the preference flow."
        body.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        body.textColor = UIColor(white: 0.93, alpha: 0.96)
        body.numberOfLines = 0

        let detailsButton = UIButton(type: .system)
        detailsButton.translatesAutoresizingMaskIntoConstraints = false
        detailsButton.setTitle("View Privacy Policy", for: .normal)
        detailsButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 16)
        detailsButton.tintColor = UIColor(red: 0.58, green: 0.88, blue: 1.0, alpha: 1)
        detailsButton.addTarget(self, action: #selector(showPrivacySummary), for: .touchUpInside)

        policyCheckbox.translatesAutoresizingMaskIntoConstraints = false
        policyCheckbox.addTarget(self, action: #selector(toggleCheckbox(_:)), for: .touchUpInside)

        adsCheckbox.translatesAutoresizingMaskIntoConstraints = false
        adsCheckbox.addTarget(self, action: #selector(toggleCheckbox(_:)), for: .touchUpInside)

        continueButton.translatesAutoresizingMaskIntoConstraints = false
        continueButton.setTitle("Continue", for: .normal)
        continueButton.titleLabel?.font = UIFont.boldSystemFont(ofSize: 18)
        continueButton.backgroundColor = UIColor(red: 0.14, green: 0.62, blue: 0.30, alpha: 1)
        continueButton.tintColor = .white
        continueButton.layer.cornerRadius = 14
        continueButton.addTarget(self, action: #selector(acceptFlow), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [title, body, detailsButton, policyCheckbox, adsCheckbox, continueButton])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .vertical
        stack.spacing = 16
        card.addSubview(stack)

        NSLayoutConstraint.activate([
            card.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            card.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            card.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.78),
            card.widthAnchor.constraint(lessThanOrEqualToConstant: 520),

            stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -22),
            stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -22),

            continueButton.heightAnchor.constraint(equalToConstant: 52)
        ])
    }

    @objc private func toggleCheckbox(_ sender: ConsentCheckboxButton) {
        sender.isChecked.toggle()
        refreshButtonState()
    }

    @objc private func acceptFlow() {
        guard policyCheckbox.isChecked, adsCheckbox.isChecked else { return }
        onAccept?()
    }

    @objc private func showPrivacySummary() {
        if let url = URL(string: "https://avukatka.github.io/kaptanmemo-privacy/") {
            UIApplication.shared.open(url)
        }
    }

    private func refreshButtonState() {
        let enabled = policyCheckbox.isChecked && adsCheckbox.isChecked
        continueButton.isEnabled = enabled
        continueButton.alpha = enabled ? 1.0 : 0.45
    }
}

final class ConsentCheckboxButton: UIButton {
    var isChecked = false {
        didSet { refreshTitle() }
    }

    private let titleText: String

    init(title: String) {
        self.titleText = title
        super.init(frame: .zero)
        contentHorizontalAlignment = .left
        titleLabel?.numberOfLines = 0
        titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        setTitleColor(UIColor(white: 0.95, alpha: 1), for: .normal)
        refreshTitle()
    }

    required init?(coder: NSCoder) {
        fatalError()
    }

    private func refreshTitle() {
        let prefix = isChecked ? "[x]" : "[ ]"
        setTitle("\(prefix) \(titleText)", for: .normal)
    }
}
