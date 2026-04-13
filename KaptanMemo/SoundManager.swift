import AVFoundation
import UIKit

// MARK: - Sound Mode
enum SoundMode: Int, CaseIterable {
    case all = 0       // FX + Music
    case fxOnly        // Sadece FX
    case musicOnly     // Sadece Müzik
    case muted         // Tümü kapalı

    var icon: String {
        switch self {
        case .all:       return "♪ FX"
        case .fxOnly:    return "FX"
        case .musicOnly: return "♪"
        case .muted:     return "✕"
        }
    }
    var next: SoundMode {
        SoundMode(rawValue: (rawValue + 1) % SoundMode.allCases.count) ?? .all
    }
}

final class SoundManager {
    static let shared = SoundManager()
    private let maxEffectDuration: TimeInterval = 3.0

    private final class ActiveFileSound {
        let name: String
        let player: AVAudioPlayer

        init(name: String, player: AVAudioPlayer) {
            self.name = name
            self.player = player
        }
    }

    private var engine = AVAudioEngine()
    private var players: [String: AVAudioPlayerNode] = [:]
    private var buffers:  [String: AVAudioPCMBuffer]  = [:]
    private var bundledSoundURLs: [String: URL] = [:]
    private var bundledSoundData: [String: Data] = [:]
    private var activeFilePlayers: [ActiveFileSound] = []
    private var lastPlayTimes: [String: CFTimeInterval] = [:]
    private var isAudioSuspended = false

    private(set) var soundMode: SoundMode = {
        let raw = UserDefaults.standard.integer(forKey: "soundMode")
        return SoundMode(rawValue: raw) ?? .all
    }()

    private init() {
        setupSession()
        buildSounds()
        try? engine.start()
    }

    private func setupSession() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    // MARK: - Programmatic Sound Generation
    private let sampleRate: Double = 44100

    private func makeSineBuffer(freq: Float, duration: Float, envelope: [Float] = [],
                                 volume: Float = 0.5) -> AVAudioPCMBuffer? {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let frameCount = AVAudioFrameCount(sampleRate * Double(duration))
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buf.frameLength = frameCount
        let data = buf.floatChannelData![0]
        for i in 0..<Int(frameCount) {
            let t = Float(i) / Float(sampleRate)
            var amp = volume
            // Simple ADSR-like envelope: attack/release
            let attack = duration * 0.05
            let release = duration * 0.3
            if t < attack { amp *= t / attack }
            else if t > duration - release { amp *= (duration - t) / release }
            data[i] = sinf(2 * .pi * freq * t) * amp
        }
        return buf
    }

    private func makeNoiseBuffer(duration: Float, lowPass: Float = 800, volume: Float = 0.4) -> AVAudioPCMBuffer? {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let frameCount = AVAudioFrameCount(sampleRate * Double(duration))
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buf.frameLength = frameCount
        let data = buf.floatChannelData![0]
        var prev: Float = 0
        let alpha = lowPass / (lowPass + Float(sampleRate) / (2 * .pi))
        for i in 0..<Int(frameCount) {
            let t = Float(i) / Float(sampleRate)
            let noise = Float.random(in: -1...1) * volume
            prev = alpha * noise + (1 - alpha) * prev
            let envMult: Float
            let attack = 0.01 * duration
            let release = 0.4 * duration
            if t < attack { envMult = t / attack }
            else if t > duration - release { envMult = max(0, (duration - t) / release) }
            else { envMult = 1.0 }
            data[i] = prev * envMult
        }
        return buf
    }

    // Sweep (ıslık sesi için)
    private func makeSweepBuffer(startFreq: Float, endFreq: Float, duration: Float, volume: Float = 0.45) -> AVAudioPCMBuffer? {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let frameCount = AVAudioFrameCount(sampleRate * Double(duration))
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buf.frameLength = frameCount
        let data = buf.floatChannelData![0]
        var phase: Float = 0
        for i in 0..<Int(frameCount) {
            let t = Float(i) / Float(sampleRate)
            let progress = t / duration
            let freq = startFreq + (endFreq - startFreq) * progress
            phase += 2 * .pi * freq / Float(sampleRate)
            let envMult: Float
            let release = 0.2 * duration
            if t > duration - release { envMult = max(0, (duration - t) / release) }
            else { envMult = 1.0 }
            data[i] = sinf(phase) * volume * envMult
        }
        return buf
    }

    // Bark/havlama - kısa, gülünç
    private func makeBarkBuffer() -> AVAudioPCMBuffer? {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let duration = 0.25
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buf.frameLength = frameCount
        let data = buf.floatChannelData![0]
        for i in 0..<Int(frameCount) {
            let t = Float(i) / Float(sampleRate)
            // Frequency drops fast to simulate "woof"
            let freq: Float = t < 0.08 ? 450 : max(180, 450 - (t - 0.08) * 3000)
            let noise = Float.random(in: -0.3...0.3)
            let envMult = t < 0.05 ? t / 0.05 : max(0, (Float(duration) - t) / Float(duration - 0.05))
            data[i] = (sinf(2 * .pi * freq * t) + noise * 0.5) * 0.5 * envMult
        }
        return buf
    }

    // "Ciyk" sesi - martı/flamingo için ince çığlık
    private func makeCiykBuffer() -> AVAudioPCMBuffer? {
        return makeSweepBuffer(startFreq: 1800, endFreq: 3500, duration: 0.18, volume: 0.4)
    }

    // Patlama - abartılı çocuk sesi gibi
    private func makeExplosionBuffer() -> AVAudioPCMBuffer? {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let duration = 0.6
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buf.frameLength = frameCount
        let data = buf.floatChannelData![0]
        for i in 0..<Int(frameCount) {
            let t = Float(i) / Float(sampleRate)
            let noise = Float.random(in: -1...1)
            let freq: Float = max(80, 300 - t * 400)
            let tone = sinf(2 * .pi * freq * t)
            let envMult = t < 0.03 ? t / 0.03 : max(0, (Float(duration) - t) / Float(duration))
            data[i] = (noise * 0.6 + tone * 0.4) * 0.6 * envMult
        }
        return buf
    }

    // Küçük patlama (ceza)
    private func makeSmallExplosionBuffer() -> AVAudioPCMBuffer? {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let duration = 0.25
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buf.frameLength = frameCount
        let data = buf.floatChannelData![0]
        for i in 0..<Int(frameCount) {
            let t = Float(i) / Float(sampleRate)
            let noise = Float.random(in: -1...1)
            let envMult = t < 0.02 ? t / 0.02 : max(0, (Float(duration) - t) / Float(duration - 0.02))
            data[i] = noise * 0.45 * envMult
        }
        return buf
    }

    // Torpil sesi - sualtı woosh
    private func makeTorpedoBuffer() -> AVAudioPCMBuffer? {
        return makeNoiseBuffer(duration: 0.35, lowPass: 200, volume: 0.3)
    }

    // Füze ıslık sesi
    private func makeMissileBuffer() -> AVAudioPCMBuffer? {
        return makeSweepBuffer(startFreq: 600, endFreq: 2200, duration: 1.2, volume: 0.4)
    }

    // Su bombası düşme sesi
    private func makeDepthChargeBuffer() -> AVAudioPCMBuffer? {
        return makeSweepBuffer(startFreq: 900, endFreq: 200, duration: 0.5, volume: 0.35)
    }

    // Çarpma / vurulma sesi
    private func makeHitBuffer() -> AVAudioPCMBuffer? {
        return makeSweepBuffer(startFreq: 300, endFreq: 100, duration: 0.2, volume: 0.4)
    }

    private func makeClapBuffer() -> AVAudioPCMBuffer? {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let duration = 0.42
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buf.frameLength = frameCount
        let data = buf.floatChannelData![0]
        let pulses: [(Float, Float)] = [(0.00, 1.0), (0.09, 0.8), (0.18, 0.65), (0.29, 0.5)]

        for i in 0..<Int(frameCount) {
            let t = Float(i) / Float(sampleRate)
            var sample: Float = 0
            for (start, amp) in pulses {
                let dt = t - start
                if dt >= 0, dt < 0.06 {
                    let env = max(0, 1 - dt / 0.06)
                    let noise = Float.random(in: -1...1)
                    sample += noise * amp * env * (dt < 0.01 ? dt / 0.01 : 1)
                }
            }
            data[i] = sample * 0.42
        }
        return buf
    }

    private func makeLevelUpBuffer() -> AVAudioPCMBuffer? {
        let sr = sampleRate
        let notes: [(Double, Double)] = [
            (523.25, 0.10),
            (659.25, 0.10),
            (783.99, 0.10),
            (1046.5, 0.22),
            (1318.5, 0.26)
        ]
        let totalFrames = Int(notes.reduce(0.0) { $0 + $1.1 } * sr)
        let format = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1)!
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(totalFrames)) else { return nil }
        buf.frameLength = AVAudioFrameCount(totalFrames)
        let data = buf.floatChannelData![0]

        var index = 0
        for (freq, dur) in notes {
            let frames = Int(dur * sr)
            var phase: Double = 0
            for i in 0..<frames {
                phase += (2 * .pi * freq) / sr
                if phase > 2 * .pi { phase -= 2 * .pi }
                let sq: Float = phase < .pi ? 0.33 : -0.33
                let tri: Float = Float(phase < .pi ? (2 * phase / .pi - 1) : (3 - 2 * phase / .pi)) * 0.12
                var sample = sq + tri
                let attack = max(1, Int(0.01 * sr))
                let release = max(1, Int(0.04 * sr))
                if i < attack { sample *= Float(i) / Float(attack) }
                if i > frames - release { sample *= Float(frames - i) / Float(release) }
                data[index] = sample
                index += 1
            }
        }
        return buf
    }

    private func makeBonusBeatBuffer() -> AVAudioPCMBuffer? {
        let sr = sampleRate
        let pattern: [(Double, Double)] = [
            (784.0, 0.06), (0.0, 0.03),
            (988.0, 0.06), (0.0, 0.03),
            (1174.0, 0.07), (0.0, 0.03),
            (988.0, 0.06), (0.0, 0.02),
            (1318.5, 0.12), (1568.0, 0.15)
        ]
        let totalFrames = Int(pattern.reduce(0.0) { $0 + $1.1 } * sr)
        let format = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1)!
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(totalFrames)) else { return nil }
        buf.frameLength = AVAudioFrameCount(totalFrames)
        let data = buf.floatChannelData![0]

        var index = 0
        for (freq, dur) in pattern {
            let frames = Int(dur * sr)
            var phase: Double = 0
            for i in 0..<frames {
                var sample: Float = 0
                if freq > 0 {
                    phase += (2 * .pi * freq) / sr
                    if phase > 2 * .pi { phase -= 2 * .pi }
                    let square: Float = phase < .pi ? 0.28 : -0.28
                    let octavePhase = phase * 0.5
                    let octave: Float = octavePhase < .pi ? 0.10 : -0.10
                    sample = square + octave

                    let attack = max(1, Int(0.004 * sr))
                    let release = max(1, Int(0.025 * sr))
                    if i < attack { sample *= Float(i) / Float(attack) }
                    if i > frames - release { sample *= Float(frames - i) / Float(release) }
                }
                data[index] = sample
                index += 1
            }
        }
        return buf
    }

    private func makeHullCrashBuffer() -> AVAudioPCMBuffer? {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let duration = 0.85
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buf.frameLength = frameCount
        let data = buf.floatChannelData![0]

        var rumblePhase: Float = 0
        for i in 0..<Int(frameCount) {
            let t = Float(i) / Float(sampleRate)
            let clangEnv = max(0, 1 - t / 0.18)
            let clang = (sinf(2 * .pi * 1680 * t) * 0.28 + sinf(2 * .pi * 1240 * t) * 0.18) * clangEnv

            rumblePhase += 2 * .pi * max(42, 120 - t * 90) / Float(sampleRate)
            let rumble = sinf(rumblePhase) * max(0, 1 - t / 0.85) * 0.34

            let debris = Float.random(in: -1...1) * max(0, 1 - t / 0.28) * 0.18
            data[i] = clang + rumble + debris
        }
        return buf
    }

    private func makeUnderwaterBlastBuffer() -> AVAudioPCMBuffer? {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let duration = 0.7
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else { return nil }
        buf.frameLength = frameCount
        let data = buf.floatChannelData![0]

        var phase: Float = 0
        var filteredNoise: Float = 0
        for i in 0..<Int(frameCount) {
            let t = Float(i) / Float(sampleRate)
            let freq = max(55, 180 - t * 140)
            phase += 2 * .pi * freq / Float(sampleRate)
            let env = max(0 as Float, 1 - t / Float(duration))
            let tone = sinf(phase) * env * 0.28
            let noise = Float.random(in: -1...1) * 0.20
            filteredNoise = filteredNoise * 0.86 + noise * 0.14
            let bubble = filteredNoise * max(0, 1 - t / 0.42)
            data[i] = tone + bubble
        }
        return buf
    }

    // MARK: - 8-bit Arka Plan Müziği
    private var musicPlayer: AVAudioPlayerNode?
    private var musicBuffer: AVAudioPCMBuffer?
    private var isMusicPlaying = false

    func cycleSoundMode() {
        soundMode = soundMode.next
        UserDefaults.standard.set(soundMode.rawValue, forKey: "soundMode")
        // Müzik durumu güncelle
        switch soundMode {
        case .all, .musicOnly:
            if !isAudioSuspended { resumeBackgroundMusic() }
        case .fxOnly, .muted:
            stopBackgroundMusic()
        }
    }

    private func resumeBackgroundMusic() {
        startBackgroundMusic()
    }

    func startBackgroundMusic() {
        guard !isAudioSuspended else { return }
        guard soundMode == .all || soundMode == .musicOnly else { return }
        guard !isMusicPlaying else { return }
        if musicBuffer == nil { musicBuffer = buildChiptuneBuffer() }
        guard let buf = musicBuffer else { return }

        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: buf.format)
        musicPlayer = player

        if !engine.isRunning { try? engine.start() }
        player.volume = 0.14
        isMusicPlaying = true
        loopMusic(player: player, buffer: buf)
        player.play()
    }

    func stopBackgroundMusic() {
        isMusicPlaying = false
        musicPlayer?.stop()
        if let p = musicPlayer { engine.detach(p) }
        musicPlayer = nil
    }

    func stopAllEffects() {
        for player in players.values {
            player.stop()
            player.reset()
        }
        for activeSound in activeFilePlayers {
            activeSound.player.stop()
        }
        activeFilePlayers.removeAll()
    }

    func stop(_ name: String) {
        if let player = players[name] {
            player.stop()
            player.reset()
        }
        for activeSound in activeFilePlayers where activeSound.name == name {
            activeSound.player.stop()
        }
        activeFilePlayers.removeAll { $0.name == name || !$0.player.isPlaying }
    }

    func setAudioSuspended(_ suspended: Bool) {
        isAudioSuspended = suspended
        if suspended {
            stopBackgroundMusic()
            stopAllEffects()
        }
    }

    private func loopMusic(player: AVAudioPlayerNode, buffer: AVAudioPCMBuffer) {
        player.scheduleBuffer(buffer) { [weak self, weak player] in
            guard let self, let player, self.isMusicPlaying else { return }
            DispatchQueue.main.async { self.loopMusic(player: player, buffer: buffer) }
        }
    }

    /// Programatik 8-bit chiptune sentezi (130 BPM, kare dalga)
    private func buildChiptuneBuffer() -> AVAudioPCMBuffer? {
        let sr  = sampleRate
        let bpm = 130.0
        let q   = 60.0 / bpm         // dörtlük = 0.4615 sn
        let e   = q / 2              // sekizlik
        let h   = q * 2              // yarım

        // (frekans Hz, süre sn)  — 0.0 Hz = sus
        // Amiga tarzı macera melodisi — 4 cümle × 2 bar
        let melody: [(Double, Double)] = [
            // Cümle 1
            (392.0, e),(392.0, e),(523.3, q),(392.0, q),(329.6, e),(349.2, e),(392.0, h),
            // Cümle 2
            (440.0, e),(440.0, e),(587.3, q),(440.0, q),(392.0, e),(415.3, e),(440.0, h),
            // Cümle 3 (yükseliş)
            (523.3, e),(587.3, e),(659.3, e),(523.3, e),(493.9, e),(440.0, e),(493.9, h),
            // Cümle 4 (çözüm)
            (392.0, e),(440.0, e),(523.3, e),(493.9, e),(440.0, q),(392.0, q),(0.0, h),
        ]

        let totalFrames = Int(melody.reduce(0.0) { $0 + $1.1 } * sr)
        let format = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1)!
        guard let buf = AVAudioPCMBuffer(pcmFormat: format,
                                          frameCapacity: AVAudioFrameCount(totalFrames)) else { return nil }
        buf.frameLength = AVAudioFrameCount(totalFrames)
        let data = buf.floatChannelData![0]

        var idx = 0
        for (freq, dur) in melody {
            let noteLen = Int(dur * sr)
            let attack  = max(1, Int(0.008 * sr))
            let release = max(1, Int(0.030 * sr))
            var phase: Double = 0

            for i in 0..<noteLen {
                var sample: Float = 0
                if freq > 0 {
                    phase += (2.0 * .pi * freq) / sr
                    if phase > 2.0 * .pi { phase -= 2.0 * .pi }
                    // Kare dalga (%50 görev döngüsü) + hafif üçgen karışımı
                    let sq: Float = phase < .pi ? 0.35 : -0.35
                    let tr: Float = Float(phase < .pi
                        ? (2.0 * phase / .pi - 1.0)
                        : (3.0 - 2.0 * phase / .pi)) * 0.15
                    sample = sq + tr
                    // Zarf
                    if i < attack  { sample *= Float(i) / Float(attack) }
                    if i > noteLen - release { sample *= Float(noteLen - i) / Float(release) }
                }
                data[idx] = sample
                idx += 1
            }
        }
        return buf
    }

    // MARK: - Build all sounds
    private func buildSounds() {
        bundledSoundURLs["depthcharge"] = Bundle.main.url(forResource: "bomba", withExtension: "m4a")
        bundledSoundURLs["missile"] = Bundle.main.url(forResource: "rocket", withExtension: "m4a")
        bundledSoundURLs["torpedoEnemy"] = Bundle.main.url(forResource: "torpido", withExtension: "m4a")
        bundledSoundURLs["torpedoPlayer"] = Bundle.main.url(forResource: "torpido2", withExtension: "m4a")
        bundledSoundURLs["sonar"] = Bundle.main.url(forResource: "sonar", withExtension: "m4a")
        bundledSoundURLs["chip"] = Bundle.main.url(forResource: "chip", withExtension: "mp3")

        for (name, url) in bundledSoundURLs {
            if let data = try? Data(contentsOf: url, options: [.mappedIfSafe]) {
                bundledSoundData[name] = data
            }
        }

        let definitions: [(String, AVAudioPCMBuffer?)] = [
            ("explosion",       makeExplosionBuffer()),
            ("penalty",         makeSmallExplosionBuffer()),
            ("bark",            makeBarkBuffer()),
            ("ciyk",            makeCiykBuffer()),
            ("torpedoEnemy",    makeTorpedoBuffer()),
            ("torpedoPlayer",   makeTorpedoBuffer()),
            ("missile",         makeMissileBuffer()),
            ("depthcharge",     makeDepthChargeBuffer()),
            ("hit",             makeHitBuffer()),
            ("playerHit",       makeExplosionBuffer()),
            ("clap",            makeClapBuffer()),
            ("bonusbeat",       makeBonusBeatBuffer()),
            ("hullcrash",       makeHullCrashBuffer()),
            ("underwaterblast", makeUnderwaterBlastBuffer()),
            ("levelup",         makeLevelUpBuffer()),
        ]

        for (name, buffer) in definitions {
            guard let buf = buffer else { continue }
            let player = AVAudioPlayerNode()
            engine.attach(player)
            engine.connect(player, to: engine.mainMixerNode, format: buf.format)
            players[name] = player
            buffers[name] = buf
        }
    }

    // MARK: - Play
    func play(_ name: String, volume: Float = 1.0) {
        guard !isAudioSuspended else { return }
        guard soundMode == .all || soundMode == .fxOnly else { return }
        let now = CACurrentMediaTime()
        let minimumGap: CFTimeInterval
        switch name {
        case "missile":
            minimumGap = 0.18
        case "torpedoEnemy", "torpedoPlayer":
            minimumGap = 0.12
        case "depthcharge":
            minimumGap = 0.20
        case "sonar":
            minimumGap = 1.0
        default:
            minimumGap = 0.02
        }
        if let last = lastPlayTimes[name], now - last < minimumGap {
            return
        }
        lastPlayTimes[name] = now

        if playBundledSoundIfAvailable(named: name, volume: volume) {
            return
        }

        guard let player = players[name], let buf = buffers[name] else { return }
        if !engine.isRunning { try? engine.start() }
        player.volume = volume
        player.scheduleBuffer(buf, completionHandler: nil)
        if !player.isPlaying { player.play() }
    }

    @discardableResult
    private func playBundledSoundIfAvailable(named name: String, volume: Float) -> Bool {
        guard let soundData = bundledSoundData[name] ?? bundledSoundURLs[name].flatMap({ try? Data(contentsOf: $0, options: [.mappedIfSafe]) }) else {
            return false
        }
        do {
            let player = try AVAudioPlayer(data: soundData)
            player.volume = volume
            if player.duration > maxEffectDuration {
                player.currentTime = 0
            }
            player.prepareToPlay()
            player.play()
            activeFilePlayers.append(ActiveFileSound(name: name, player: player))
            if player.duration > maxEffectDuration {
                DispatchQueue.main.asyncAfter(deadline: .now() + maxEffectDuration) { [weak self, weak player] in
                    player?.stop()
                    self?.activeFilePlayers.removeAll { $0.player === player || !$0.player.isPlaying }
                }
            }
            activeFilePlayers.removeAll { !$0.player.isPlaying }
            return true
        } catch {
            return false
        }
    }

    // Convenience
    func playExplosion()    { play("explosion") }
    func playPenalty()      { play("penalty") }
    func playBark()         { play("bark") }           // köpekbalığı vurulma
    func playCiyk()         { play("ciyk") }           // martı / flamingo
    func playEnemyTorpedo() { play("torpedoEnemy", volume: 0.62) }
    func playPlayerTorpedo(){ play("torpedoPlayer", volume: 0.66) }
    func playMissile()      { play("missile", volume: 0.74) }
    func playDepthCharge()  { play("depthcharge", volume: 0.5) }
    func playHit()          { play("hit") }
    func playPlayerHit()    { play("playerHit") }
    func playClap()         { play("clap", volume: 0.75) }
    func playBonusBeat()    { play("bonusbeat", volume: 0.68) }
    func playHullCrash()    { play("hullcrash", volume: 1.0) }
    func playUnderwaterBlast() { play("underwaterblast", volume: 0.82) }
    func playLevelUp()      { play("levelup", volume: 0.72) }
    func playSonar()        { play("sonar", volume: 0.72) }
    func playChip()         { play("chip", volume: 0.82) }
}
