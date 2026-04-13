import UIKit
import SpriteKit
import AVFoundation

// MARK: - Game View Controller
// Akış: 1.mp4 → 2.mp4 → 3.mp4 (metin overlay'li) → splash (font background.jpg + font.png) → MenuScene
class GameViewController: UIViewController {

    // MARK: - Properties
    private var player:      AVPlayer?
    private var playerLayer: AVPlayerLayer?
    private var videoHostView: UIView?
    private var introObserverToken: NSObjectProtocol?   // her video için TEK token (end)
    private var introErrorToken:    NSObjectProtocol?   // hata token'ı
    private var introVideoTimer:    DispatchWorkItem?   // per-video güvenlik timeout'u

    private var introSongPlayer:    AVAudioPlayer?
    private var splashAmbientPlayer: AVAudioPlayer?

    private weak var introTextLabel: UILabel?
    private weak var splashBgView:   UIImageView?
    private weak var fontLogoView:   UIImageView?
    private weak var introTapGesture: UITapGestureRecognizer?

    private var introStep      = 0      // 1, 2, 3 = video; 4 = splash
    private var isAdvancing    = false  // double-fire koruması
    private var splashTapReady = false  // dokunmayı ilk 2 sn bloklar

    private var didKickOffGameCenterAuth = false
    private var didStartIntro  = false
    private var hasShownMenu   = false
    private var isIntroFinishing = false

    // İptal edilebilir global timeout — splash açılınca iptal edilir
    private var globalTimeoutItem: DispatchWorkItem?

    private lazy var privacyButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.translatesAutoresizingMaskIntoConstraints = false
        var cfg = UIButton.Configuration.plain()
        cfg.title = "Privacy"
        cfg.baseForegroundColor = .white
        cfg.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12)
        btn.configuration = cfg
        btn.tintColor = .white
        btn.backgroundColor = UIColor(white: 0, alpha: 0.42)
        btn.layer.cornerRadius = 12
        btn.clipsToBounds = true
        btn.isHidden = true
        btn.addTarget(self, action: #selector(openPrivacyOptions), for: .touchUpInside)
        return btn
    }()

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        (view as? SKView)?.backgroundColor = .black
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let skView = view as? SKView, skView.scene == nil else { return }
        guard !didStartIntro else { return }
        let raw = skView.bounds.size
        guard raw.width > 0, raw.height > 0 else { return }
        didStartIntro = true

        SoundManager.shared.setAudioSuspended(true)
        skView.presentScene(nil)
        skView.ignoresSiblingOrder = true
        skView.backgroundColor = .black
        installPrivacyButtonIfNeeded()

        #if DEBUG
        skView.showsFPS = false; skView.showsNodeCount = false
        #endif

        let sceneSize = CGSize(width: max(raw.width, raw.height),
                               height: min(raw.width, raw.height))

        // Emniyet timeout: 45 sn — splash açılınca iptal edilir
        let timeoutItem = DispatchWorkItem { [weak self] in
            guard let self, !self.hasShownMenu else { return }
            print("⚠️ globalTimeout tetiklendi — introStep=\(self.introStep)")
            self.cleanupAll()
            self.showMenu(sceneSize: sceneSize)
        }
        globalTimeoutItem = timeoutItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 45.0, execute: timeoutItem)

        playIntroSequence(sceneSize: sceneSize)
    }

    // MARK: - Intro Video Sequence

    private let introTexts = ["", "HE WAS IN PEACE", "THEY CAME FOR HIS SEA…", "…HE FOUGHT BACK."]

    private func playIntroSequence(sceneSize: CGSize) {
        introStep  = 1
        isAdvancing = false
        playVideoStep(sceneSize: sceneSize)
    }

    private func playVideoStep(sceneSize: CGSize) {
        // introStep 1–3: video oynat; diğerlerinde splash'e geç
        guard introStep >= 1, introStep <= 3 else {
            showIntroSplash(sceneSize: sceneSize)
            return
        }

        guard let url = Bundle.main.url(forResource: "\(introStep)", withExtension: "mp4") else {
            print("⚠️ intro video \(introStep).mp4 bundle'da bulunamadı — atlanıyor")
            // Dosya bulunamadı — bir sonraki adıma geç
            introStep += 1
            playVideoStep(sceneSize: sceneSize)
            return
        }
        print("▶️ intro video \(introStep).mp4 oynatılıyor: \(url.lastPathComponent)")

        isAdvancing = false   // yeni video başlıyor, kilit aç

        // Önceki host'u temizle
        removeVideoObserver()
        cleanupVideoHost()
        introTextLabel?.removeFromSuperview()

        // Host view (SKView'ın üstünde)
        let host = UIView(frame: view.bounds)
        host.backgroundColor = .black
        host.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.alpha = 0
        view.addSubview(host)
        videoHostView = host

        // AVPlayer
        let item   = AVPlayerItem(url: url)
        let avp    = AVPlayer(playerItem: item)
        self.player = avp

        let layer = AVPlayerLayer(player: avp)
        layer.frame        = host.bounds
        layer.videoGravity = .resizeAspectFill
        host.layer.addSublayer(layer)
        self.playerLayer = layer

        UIView.animate(withDuration: 0.45) { host.alpha = 1 }

        // Altın metin
        let text = introTexts[introStep]
        if !text.isEmpty {
            let lbl = UILabel()
            lbl.text          = text
            lbl.textColor     = UIColor(red: 1.0, green: 0.88, blue: 0.28, alpha: 1)
            lbl.font          = UIFont.boldSystemFont(ofSize: 58)   // 34 × 1.70 ≈ 58
            lbl.textAlignment = .center
            lbl.numberOfLines = 0
            lbl.translatesAutoresizingMaskIntoConstraints = false
            lbl.alpha = 0
            lbl.layer.shadowColor   = UIColor.black.cgColor
            lbl.layer.shadowOpacity = 0.85
            lbl.layer.shadowRadius  = 4
            lbl.layer.shadowOffset  = .zero
            host.addSubview(lbl)
            introTextLabel = lbl
            NSLayoutConstraint.activate([
                lbl.centerXAnchor.constraint(equalTo: host.centerXAnchor),
                lbl.centerYAnchor.constraint(equalTo: host.centerYAnchor),
                lbl.widthAnchor.constraint(lessThanOrEqualTo: host.widthAnchor, multiplier: 0.82)
            ])
            UIView.animate(withDuration: 0.55, delay: 0.6) { lbl.alpha = 1 }
        }

        // Tap-to-skip
        let tap = UITapGestureRecognizer(target: self, action: #selector(introTapped))
        view.addGestureRecognizer(tap)
        introTapGesture = tap

        // Video bitiş — block-based, step'i capture eder (double-fire koruması)
        let capturedStep = introStep
        let startDate    = Date()
        let minDisplay: TimeInterval = 1.8   // her video en az bu kadar görünür

        // Bir sonraki adıma geçiş — end veya error veya timeout'tan çağrılır
        let advance: () -> Void = { [weak self] in
            guard let self,
                  self.introStep == capturedStep,
                  !self.isAdvancing else { return }
            self.isAdvancing = true
            self.removeVideoObserver()
            self.removeTapGesture()

            let elapsed  = Date().timeIntervalSince(startDate)
            let waitMore = max(0, minDisplay - elapsed)

            DispatchQueue.main.asyncAfter(deadline: .now() + waitMore) { [weak self] in
                guard let self else { return }
                UIView.animate(withDuration: 0.35) {
                    self.videoHostView?.alpha = 0
                } completion: { _ in
                    self.cleanupVideoHost()
                    self.introTextLabel?.removeFromSuperview()
                    self.introTextLabel = nil
                    self.isAdvancing = false
                    self.introStep  += 1
                    self.playVideoStep(sceneSize: sceneSize)
                }
            }
        }

        // Normal bitiş
        introObserverToken = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item, queue: .main) { _ in advance() }

        // Hata durumu (codec hatası, eksik dosya vb.) — yine de ilerle
        introErrorToken = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item, queue: .main) { note in
                let err = note.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error
                print("⚠️ intro video \(capturedStep) hata: \(err?.localizedDescription ?? "bilinmiyor")")
                advance()
            }

        // Per-video timeout (15 sn): video donmuşsa yine ilerle
        let workItem = DispatchWorkItem { advance() }
        introVideoTimer = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 15.0, execute: workItem)

        avp.play()
    }

    private func removeVideoObserver() {
        if let t = introObserverToken {
            NotificationCenter.default.removeObserver(t)
            introObserverToken = nil
        }
        if let t = introErrorToken {
            NotificationCenter.default.removeObserver(t)
            introErrorToken = nil
        }
        introVideoTimer?.cancel()
        introVideoTimer = nil
    }

    @objc private func introTapped() {
        removeTapGesture()
        removeVideoObserver()
        isAdvancing = false

        let sceneSize = storedSceneSize()

        if introStep >= 1, introStep <= 3 {
            cleanupVideoHost()
            introTextLabel?.removeFromSuperview(); introTextLabel = nil
            showIntroSplash(sceneSize: sceneSize)
        } else if introStep == 4 {
            finishIntroToMenu(sceneSize: sceneSize)
        }
    }

    private func cleanupVideoHost() {
        playerLayer?.removeFromSuperlayer(); playerLayer = nil
        player = nil
        videoHostView?.removeFromSuperview(); videoHostView = nil
    }

    private func removeTapGesture() {
        if let g = introTapGesture { view.removeGestureRecognizer(g); introTapGesture = nil }
    }

    // MARK: - Splash

    private func showIntroSplash(sceneSize: CGSize) {
        guard splashBgView == nil else { return }   // double-call koruması
        print("🌊 showIntroSplash çağrıldı")
        // Video akışı bitti — global timeout artık gerekmez, iptal et
        globalTimeoutItem?.cancel()
        globalTimeoutItem = nil
        cleanupVideoHost()
        introStep = 4
        storeSceneSize(sceneSize)

        // ── Arka plan ────────────────────────────────────────────────────
        let bgImg = UIImage(named: "font background")
                 ?? loadBundleImage("font background", ext: "jpg")
        let bgView: UIImageView
        if let img = bgImg { bgView = UIImageView(image: img) }
        else {
            bgView = UIImageView()
            bgView.backgroundColor = UIColor(red: 0.04, green: 0.06, blue: 0.14, alpha: 1)
        }
        bgView.translatesAutoresizingMaskIntoConstraints = false
        bgView.contentMode = .scaleAspectFit          // Tüm cihazlarda tam görüntü (iPhone'da kırpma yok)
        bgView.backgroundColor = UIColor(red: 0.04, green: 0.06, blue: 0.14, alpha: 1)
        bgView.clipsToBounds = true
        bgView.alpha = 0
        view.addSubview(bgView)
        NSLayoutConstraint.activate([
            bgView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bgView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bgView.topAnchor.constraint(equalTo: view.topAnchor),
            bgView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        view.layoutIfNeeded()
        splashBgView = bgView

        // ── Logo ─────────────────────────────────────────────────────────
        let logoImg  = UIImage(named: "font") ?? loadBundleImage("font", ext: "png")
        let logoView = UIImageView(image: logoImg)
        logoView.contentMode = .scaleAspectFit
        logoView.translatesAutoresizingMaskIntoConstraints = false
        bgView.addSubview(logoView)
        let logoW: CGFloat = min(view.bounds.width * 0.58, 420)
        let logoH: CGFloat = {
            if let img = logoImg, img.size.width > 0 {
                return img.size.height / img.size.width * logoW
            }
            return logoW * 0.35
        }()
        NSLayoutConstraint.activate([
            logoView.widthAnchor.constraint(equalToConstant: logoW),
            logoView.heightAnchor.constraint(equalToConstant: logoH),
            logoView.centerXAnchor.constraint(equalTo: bgView.centerXAnchor)
        ])
        // Logo yukarıda başlayacak (ekran dışı)
        let logoTopConstraint = logoView.topAnchor.constraint(equalTo: bgView.topAnchor,
                                                               constant: -(logoH + 40))
        logoTopConstraint.isActive = true
        view.layoutIfNeeded()
        fontLogoView = logoView

        // ── Dokunarak geç ────────────────────────────────────────────────
        let tap = UITapGestureRecognizer(target: self, action: #selector(splashTapped))
        view.addGestureRecognizer(tap)
        introTapGesture = tap

        // ── Tap grace period: ilk 2 sn tapleri yoksay ──────────────────
        splashTapReady = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            self?.splashTapReady = true
            print("✅ splashTapReady = true")
        }

        // ── Otomatik geçiş timeri — SPLASH AÇILIR AÇILMAZ başlar (10 sn) ─
        let splashSceneSize = sceneSize
        DispatchQueue.main.asyncAfter(deadline: .now() + 10.0) { [weak self] in
            guard let self, !self.hasShownMenu else { return }
            print("⏱ 10s auto-advance tetiklendi")
            self.finishIntroToMenu(sceneSize: splashSceneSize)
        }

        // ── Arka planı göster → sesleri başlat → logoyu düşür ───────────
        UIView.animate(withDuration: 0.55) { bgView.alpha = 1 } completion: { [weak self] _ in
            guard let self else { return }
            self.playAmbientSplashSounds()
            self.playIntroSong()
            self.dropLogo(logoView: logoView,
                          logoTopConstraint: logoTopConstraint,
                          logoH: logoH,
                          bgView: bgView)
        }
    }

    private func dropLogo(logoView: UIImageView,
                          logoTopConstraint: NSLayoutConstraint,
                          logoH: CGFloat,
                          bgView: UIView) {
        // Logo altına düşsün: top = bgView.bounds.height - logoH (tam alt kenar)
        let finalTop = bgView.bounds.height - logoH
        logoTopConstraint.constant = finalTop
        UIView.animate(withDuration: 0.72, delay: 0.15,
                       options: [.curveEaseIn],
                       animations: { bgView.layoutIfNeeded() }) { _ in
            // Çarpma zıplaması
            UIView.animate(withDuration: 0.12) {
                logoView.transform = CGAffineTransform(scaleX: 1.18, y: 0.78)
            } completion: { _ in
                UIView.animate(withDuration: 0.22, delay: 0,
                               usingSpringWithDamping: 0.55, initialSpringVelocity: 0.5) {
                    logoView.transform = .identity
                }
            }
        }
    }

    @objc private func splashTapped() {
        guard splashTapReady else {
            print("👆 splashTapped — grace period, görmezden gelindi")
            return
        }
        print("👆 splashTapped — finishIntroToMenu çağrılıyor")
        finishIntroToMenu(sceneSize: storedSceneSize())
    }

    private func finishIntroToMenu(sceneSize: CGSize) {
        print("🚪 finishIntroToMenu — çağıran: \(Thread.callStackSymbols.dropFirst().prefix(3).joined(separator: "\n  "))")
        guard !isIntroFinishing else { return }
        isIntroFinishing = true
        removeTapGesture()
        stopAllIntroAudio()

        UIView.animate(withDuration: 0.55) { [weak self] in
            self?.splashBgView?.alpha = 0
        } completion: { [weak self] _ in
            self?.cleanupAll()
            self?.showMenu(sceneSize: sceneSize)
        }
    }

    private func cleanupAll() {
        removeVideoObserver()
        cleanupVideoHost()
        introTextLabel?.removeFromSuperview(); introTextLabel = nil
        splashBgView?.removeFromSuperview();   splashBgView = nil
        fontLogoView = nil
        removeTapGesture()
    }

    // MARK: - Menu

    private func showMenu(sceneSize: CGSize) {
        guard let skView = view as? SKView else { return }
        guard !hasShownMenu else { return }
        stopAllIntroAudio()
        SoundManager.shared.setAudioSuspended(true)

        let presentOnce: () -> Void = { [weak self, weak skView] in
            guard let self, let skView, !self.hasShownMenu else { return }
            self.hasShownMenu = true
            let menu = MenuScene(size: sceneSize)
            menu.scaleMode = .resizeFill
            skView.presentScene(menu, transition: SKTransition.fade(withDuration: 0.4))
            PrivacyConsentManager.shared.updatePrivacyButton(self.privacyButton)
        }

        PrivacyConsentManager.shared.presentStartupFlowIfNeeded(from: self) { presentOnce() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { presentOnce() }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !didKickOffGameCenterAuth else { return }
        didKickOffGameCenterAuth = true
        GameCenterManager.shared.authenticateIfNeeded(presenter: self)
        AdManager.shared.startIfPossible()
        Task { await IAPManager.shared.loadProduct() }
        Task { await IAPManager.shared.restorePurchases() }
    }

    @objc private func openPrivacyOptions() {
        PrivacyConsentManager.shared.presentPrivacyOptions(from: self)
    }

    private func installPrivacyButtonIfNeeded() {
        guard privacyButton.superview == nil else { return }
        view.addSubview(privacyButton)
        NSLayoutConstraint.activate([
            privacyButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            privacyButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 10)
        ])
    }

    // MARK: - Scene Size Storage

    private func storeSceneSize(_ size: CGSize) {
        objc_setAssociatedObject(self, &sceneSizeKey, size, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    }

    private func storedSceneSize() -> CGSize {
        let raw = objc_getAssociatedObject(self, &sceneSizeKey) as? CGSize ?? view.bounds.size
        return CGSize(width: max(raw.width, raw.height), height: min(raw.width, raw.height))
    }

    // MARK: - Audio

    private func activateSplashAudioSession() {
        // Splash seslerini çalmadan önce audio session'ı playback modunda aktifleştir
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    private func playIntroSong() {
        guard introSongPlayer == nil else { return }
        activateSplashAudioSession()
        guard let url = Bundle.main.url(forResource: "intro song", withExtension: "m4a") else {
            print("⚠️ intro song.m4a bundle'da bulunamadı")
            return
        }
        guard let p = try? AVAudioPlayer(contentsOf: url) else {
            print("⚠️ intro song.m4a AVAudioPlayer oluşturulamadı")
            return
        }
        p.volume = 0.88; p.numberOfLoops = 0
        p.prepareToPlay(); p.play()
        introSongPlayer = p
        print("🎵 intro song.m4a çalıyor (süre: \(String(format: "%.1f", p.duration))s)")
    }

    private func playAmbientSplashSounds() {
        guard splashAmbientPlayer == nil else { return }
        activateSplashAudioSession()
        guard let url = Bundle.main.url(forResource: "seagull", withExtension: "mp3") else {
            print("⚠️ seagull.mp3 bundle'da bulunamadı")
            return
        }
        guard let p = try? AVAudioPlayer(contentsOf: url) else {
            print("⚠️ seagull.mp3 AVAudioPlayer oluşturulamadı")
            return
        }
        p.numberOfLoops = -1; p.volume = 0.70
        p.prepareToPlay(); p.play()
        splashAmbientPlayer = p
        print("🎵 seagull.mp3 çalıyor")
    }

    private func stopAllIntroAudio() {
        introSongPlayer?.stop();     introSongPlayer    = nil
        splashAmbientPlayer?.stop(); splashAmbientPlayer = nil
    }

    private func loadBundleImage(_ name: String, ext: String) -> UIImage? {
        Bundle.main.url(forResource: name, withExtension: ext)
              .flatMap { UIImage(contentsOfFile: $0.path) }
    }

    // MARK: - Orientation

    #if os(iOS)
    override var supportedInterfaceOrientations:          UIInterfaceOrientationMask { .landscape }
    override var preferredInterfaceOrientationForPresentation: UIInterfaceOrientation  { .landscapeRight }
    override var shouldAutorotate: Bool { false }
    #endif
    override var prefersStatusBarHidden:        Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
}

private var sceneSizeKey: UInt8 = 0
