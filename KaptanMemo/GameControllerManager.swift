import GameController
import SpriteKit

// MARK: - Game Controller Manager
// MFi / Xbox / DualShock / DualSense controller desteği
// GameScene her frame'de direction / firing state'i okur.

final class GameControllerManager {

    static let shared = GameControllerManager()
    private init() {}

    // ── Okunacak state'ler (GameScene.update'de poll edilir) ──────────────
    private(set) var moveDirection:       CGVector = .zero
    private(set) var isFiringTorpedo:     Bool = false
    private(set) var isFiringMissile:     Bool = false

    /// Pause isteği: true geldiğinde GameScene okur ve false'a sıfırlar
    private(set) var pauseRequested:      Bool = false
    func clearPauseRequest() { pauseRequested = false }

    /// Herhangi bir aksiyon tuşuna basıldı (A/B/X/Y/R1/L1/R2/L2)
    /// Level sonu / oyun sonu ekranlarını geçmek için kullanılır
    private(set) var anyActionPressed:    Bool = false
    func clearActionPressed() { anyActionPressed = false }

    private(set) var isConnected:         Bool = false

    // ── Bağlı controller ──────────────────────────────────────────────────
    private var controller: GCController?

    // MARK: - Başlat / Durdur
    func startListening() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(didConnect(_:)),
            name: .GCControllerDidConnect,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(didDisconnect(_:)),
            name: .GCControllerDidDisconnect,
            object: nil
        )
        // Uygulama açılırken zaten bağlı controller varsa hemen bağla
        if let c = GCController.controllers().first { bind(c) }
    }

    func stopListening() {
        NotificationCenter.default.removeObserver(self, name: .GCControllerDidConnect,    object: nil)
        NotificationCenter.default.removeObserver(self, name: .GCControllerDidDisconnect, object: nil)
        unbind()
    }

    // MARK: - Bağlantı Yönetimi
    @objc private func didConnect(_ notification: Notification) {
        guard let c = notification.object as? GCController else { return }
        bind(c)
    }

    @objc private func didDisconnect(_ notification: Notification) {
        unbind()
    }

    private func bind(_ c: GCController) {
        unbind()
        controller  = c
        isConnected = true
        c.playerIndex = .index1

        if let ext = c.extendedGamepad {
            bindExtended(ext)
        } else if let basic = c.gamepad {
            bindBasic(basic)
        } else if let micro = c.microGamepad {
            bindMicro(micro)
        }
    }

    private func unbind() {
        controller        = nil
        isConnected       = false
        moveDirection     = .zero
        isFiringTorpedo   = false
        isFiringMissile   = false
        pauseRequested    = false
        anyActionPressed  = false
    }

    // MARK: - Extended Gamepad (Xbox / DualShock / DualSense / MFi L+R trigger'lı)
    private func bindExtended(_ pad: GCExtendedGamepad) {

        // ── Sol thumbstick → hareket ──────────────────────────────────────
        pad.leftThumbstick.valueChangedHandler = { [weak self] _, x, y in
            let dx = CGFloat(x), dy = CGFloat(y)
            // Ölü bölge: küçük gürültüyü filtrele
            let dead: CGFloat = 0.15
            self?.moveDirection = (abs(dx) < dead && abs(dy) < dead)
                ? .zero
                : CGVector(dx: dx, dy: dy)
        }

        // ── D-pad → dijital hareket (thumbstick aktif değilse) ────────────
        pad.dpad.valueChangedHandler = { [weak self] _, x, y in
            guard let self else { return }
            // Thumbstick kullanılmıyorsa d-pad'i devreye al
            if self.moveDirection == .zero {
                self.moveDirection = (x == 0 && y == 0)
                    ? .zero
                    : CGVector(dx: CGFloat(x), dy: CGFloat(y))
            }
        }

        // ── R2 (right trigger) → torpido (basılı tutulunca sürekli ateş) ─
        pad.rightTrigger.valueChangedHandler = { [weak self] _, _, pressed in
            self?.isFiringTorpedo = pressed
            if pressed { self?.anyActionPressed = true }
        }

        // ── L2 (left trigger) → füze ─────────────────────────────────────
        pad.leftTrigger.valueChangedHandler = { [weak self] _, _, pressed in
            self?.isFiringMissile = pressed
            if pressed { self?.anyActionPressed = true }
        }

        // ── R1 (right bumper) → torpido (alternatif) ─────────────────────
        pad.rightShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.isFiringTorpedo = pressed
            if pressed { self?.anyActionPressed = true }
        }

        // ── L1 (left bumper) → füze (alternatif) ─────────────────────────
        pad.leftShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.isFiringMissile = pressed
            if pressed { self?.anyActionPressed = true }
        }

        // ── A / Cross → torpido (alternatif tek tuş) ─────────────────────
        pad.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.isFiringTorpedo = pressed
            if pressed { self?.anyActionPressed = true }
        }

        // ── B / Circle → füze (alternatif tek tuş) ───────────────────────
        pad.buttonB.pressedChangedHandler = { [weak self] _, _, pressed in
            self?.isFiringMissile = pressed
            if pressed { self?.anyActionPressed = true }
        }

        // ── X / Square → anyAction (sadece devam için) ───────────────────
        pad.buttonX.pressedChangedHandler = { [weak self] _, _, pressed in
            if pressed { self?.anyActionPressed = true }
        }

        // ── Y / Triangle → anyAction ──────────────────────────────────────
        pad.buttonY.pressedChangedHandler = { [weak self] _, _, pressed in
            if pressed { self?.anyActionPressed = true }
        }

        // ── Menu / Options / Start → pause ───────────────────────────────
        pad.buttonMenu.pressedChangedHandler = { [weak self] _, _, pressed in
            if pressed { self?.pauseRequested = true; self?.anyActionPressed = true }
        }
    }

    // MARK: - Micro Gamepad (Siri Remote / Apple TV Remote)
    // D-pad → hareket, A (Select) → torpido, X (Play/Pause) → füze, Menu → pause
    private func bindMicro(_ pad: GCMicroGamepad) {
        // Siri Remote'un dokunmatik yüzeyi D-pad olarak gelir
        pad.dpad.valueChangedHandler = { [weak self] _, x, y in
            self?.moveDirection = (x == 0 && y == 0)
                ? .zero
                : CGVector(dx: CGFloat(x), dy: CGFloat(y))
        }
        // A (Select/Play düğmesi) → torpido + devam
        pad.buttonA.pressedChangedHandler = { [weak self] _, _, p in
            self?.isFiringTorpedo = p
            if p { self?.anyActionPressed = true }
        }
        // X (Play/Pause düğmesi) → füze
        pad.buttonX.pressedChangedHandler = { [weak self] _, _, p in
            self?.isFiringMissile = p
            if p { self?.anyActionPressed = true }
        }
        // Menu → pause
        pad.buttonMenu.pressedChangedHandler = { [weak self] _, _, p in
            if p { self?.pauseRequested = true; self?.anyActionPressed = true }
        }
    }

    // MARK: - Basic Gamepad (düğme + D-pad, trigger yok)
    private func bindBasic(_ pad: GCGamepad) {
        pad.dpad.valueChangedHandler = { [weak self] _, x, y in
            self?.moveDirection = (x == 0 && y == 0)
                ? .zero
                : CGVector(dx: CGFloat(x), dy: CGFloat(y))
        }
        pad.buttonA.pressedChangedHandler = { [weak self] _, _, p in
            self?.isFiringTorpedo = p; if p { self?.anyActionPressed = true }
        }
        pad.buttonB.pressedChangedHandler = { [weak self] _, _, p in
            self?.isFiringMissile = p;  if p { self?.anyActionPressed = true }
        }
        pad.buttonX.pressedChangedHandler = { [weak self] _, _, p in
            self?.isFiringTorpedo = p; if p { self?.anyActionPressed = true }
        }
        pad.buttonY.pressedChangedHandler = { [weak self] _, _, p in
            self?.isFiringMissile = p;  if p { self?.anyActionPressed = true }
        }
    }
}
