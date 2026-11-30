import AVFoundation
import Foundation

/// Battlefield sound effects, synthesised in code at launch (no audio files, nothing to license).
/// A small pool of player nodes on one AVAudioEngine plays short PCM buffers with volume and
/// stereo pan. Safe to call from any thread; never touches game state.
final class SoundFX: @unchecked Sendable {
    static let shared = SoundFX()

    enum Effect: CaseIterable {
        case rifle, machineGun, mortarLaunch, whistle, explosion, distantBoom
        case impact, diceRattle, cardFlip, cardPlay, medal, bugle, click
    }

    private let engine = AVAudioEngine()
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    private var players: [AVAudioPlayerNode] = []
    private var next = 0
    private var buffers: [Effect: [AVAudioPCMBuffer]] = [:]
    private let lock = NSLock()
    private var running = false
    private var ambience: DispatchWorkItem?

    var enabled: Bool {
        get { UserDefaults.standard.object(forKey: "sound.enabled") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "sound.enabled"); if !newValue { stopAll() } }
    }
    /// Master volume 0…1 (stored as a Double so SwiftUI's @AppStorage can share the key).
    var volume: Float {
        get { Float(UserDefaults.standard.object(forKey: "sound.volume") as? Double ?? 0.8) }
        set { UserDefaults.standard.set(Double(newValue), forKey: "sound.volume"); engine.mainMixerNode.outputVolume = newValue }
    }

    private init() {
        var synth = Synth(seed: 0x5EED_B00F)
        for e in Effect.allCases {
            buffers[e] = (0..<e.variants).compactMap { v in synth.make(e, variant: v, format: format) }
        }
        for _ in 0..<16 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        engine.mainMixerNode.outputVolume = volume
        do {
            try engine.start()
            running = true
        } catch {
            running = false      // no output device: stay silent
        }
    }

    /// Play an effect. `pan` is −1 (left) … 1 (right); `delay` in seconds.
    func play(_ e: Effect, volume v: Float = 1, pan: Float = 0, delay: Double = 0) {
        guard enabled, running else { return }
        if delay > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.play(e, volume: v, pan: pan) }
            return
        }
        guard let list = buffers[e], let buf = list.randomElement() else { return }
        lock.lock()
        let p = players[next]
        next = (next + 1) % players.count
        lock.unlock()
        if !engine.isRunning { try? engine.start() }
        engine.mainMixerNode.outputVolume = volume
        p.volume = max(0, min(1, v))
        p.pan = max(-1, min(1, pan))
        p.scheduleBuffer(buf, at: nil, options: .interrupts, completionHandler: nil)
        if !p.isPlaying { p.play() }
    }

    /// Distant guns rumbling now and then while a battle is open.
    func startAmbience() {
        stopAmbience()
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.play(.distantBoom, volume: Float.random(in: 0.12...0.3), pan: Float.random(in: -0.8...0.8))
            if Double.random(in: 0...1) < 0.3 {
                self.play(.distantBoom, volume: Float.random(in: 0.08...0.2), pan: Float.random(in: -0.8...0.8),
                          delay: Double.random(in: 0.4...1.2))
            }
            self.startAmbience()
        }
        ambience = item
        DispatchQueue.main.asyncAfter(deadline: .now() + Double.random(in: 4...11), execute: item)
    }

    func stopAmbience() {
        ambience?.cancel()
        ambience = nil
    }

    func stopAll() {
        for p in players { p.stop() }
    }
}

private extension SoundFX.Effect {
    var variants: Int {
        switch self {
        case .rifle, .impact, .explosion, .diceRattle, .cardFlip, .distantBoom: return 3
        case .machineGun, .whistle, .mortarLaunch: return 2
        default: return 1
        }
    }
}

/// Tiny procedural synthesiser: noise, one-pole filters, decaying sines.
private struct Synth {
    let sr = 44_100.0
    var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func noise() -> Float {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Float(Int64(bitPattern: state) >> 11) / Float(1 << 52)
    }

    mutating func uniform(_ r: ClosedRange<Double>) -> Double {
        r.lowerBound + Double((noise() + 1) / 2) * (r.upperBound - r.lowerBound)
    }

    mutating func make(_ e: SoundFX.Effect, variant v: Int, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        var s: [Float]
        switch e {
        case .rifle: s = rifle(v)
        case .machineGun: s = machineGun(v)
        case .mortarLaunch: s = mortarLaunch(v)
        case .whistle: s = whistle(v)
        case .explosion: s = explosion(duration: 2.2, bright: 1.0 - Double(v) * 0.15)
        case .distantBoom: s = distant(v)
        case .impact: s = impact(v)
        case .diceRattle: s = dice(v)
        case .cardFlip: s = cardFlip()
        case .cardPlay: s = cardPlay()
        case .medal: s = bell()
        case .bugle: s = bugle()
        case .click: s = click()
        }
        normalise(&s, peak: e.peak)
        guard let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(s.count)),
              let ch = buf.floatChannelData?[0] else { return nil }
        buf.frameLength = AVAudioFrameCount(s.count)
        s.withUnsafeBufferPointer { src in ch.update(from: src.baseAddress!, count: s.count) }
        return buf
    }

    private func frames(_ seconds: Double) -> Int { Int(seconds * sr) }

    private func normalise(_ s: inout [Float], peak: Float) {
        let m = s.reduce(0) { max($0, abs($1)) }
        guard m > 0 else { return }
        let k = peak / m
        for i in s.indices { s[i] *= k }
        // 4 ms fade-out to avoid clicks.
        let fade = min(s.count, 176)
        for j in 0..<fade { s[s.count - 1 - j] *= Float(j) / Float(fade) }
    }

    /// Add a lowpassed, delayed copy (a cheap echo off the trenches).
    private func echo(_ s: inout [Float], delay: Double, gain: Float) {
        let d = frames(delay)
        guard d < s.count else { return }
        var lp: Float = 0
        for i in stride(from: s.count - 1, through: d, by: -1) {
            lp += 0.15 * (s[i - d] - lp)
            s[i] += lp * gain
        }
    }

    mutating func rifle(_ v: Int) -> [Float] {
        let n = frames(0.55)
        var out = [Float](repeating: 0, count: n)
        var lp: Float = 0, lp2: Float = 0
        let bodyCut = Float(0.07 + Double(v) * 0.02)
        for i in 0..<n {
            let t = Float(Double(i) / sr)
            let x = noise()
            lp += bodyCut * (x - lp)
            lp2 += 0.02 * (x - lp2)
            let crack = x * exp(-t * 80)
            let body = lp * exp(-t * 16) * 3.2
            let tail = lp2 * exp(-t * 5) * 3
            out[i] = crack * 0.5 + body + tail
        }
        echo(&out, delay: 0.09 + Double(v) * 0.03, gain: 0.35)
        return out
    }

    mutating func machineGun(_ v: Int) -> [Float] {
        let rounds = 10 + v * 3
        let interval = 0.068
        let n = frames(Double(rounds) * interval + 0.5)
        var out = [Float](repeating: 0, count: n)
        for r in 0..<rounds {
            let start = frames(Double(r) * interval + uniform(0...0.006))
            var lp: Float = 0
            let amp = Float(0.75 + uniform(0...0.25))
            for j in 0..<frames(0.14) where start + j < n {
                let t = Float(Double(j) / sr)
                let x = noise()
                lp += 0.09 * (x - lp)
                out[start + j] += (x * exp(-t * 110) * 0.45 + lp * exp(-t * 28) * 2.6) * amp
            }
        }
        var tail: Float = 0
        for i in 0..<n {
            tail += 0.01 * (noise() - tail)
            let t = Double(i) / sr
            out[i] += tail * Float(min(1, t * 4) * exp(-max(0, t - Double(rounds) * interval) * 4)) * 2
        }
        echo(&out, delay: 0.11, gain: 0.25)
        return out
    }

    mutating func mortarLaunch(_ v: Int) -> [Float] {
        let n = frames(0.6)
        var out = [Float](repeating: 0, count: n)
        var phase = 0.0, lp: Float = 0
        for i in 0..<n {
            let t = Double(i) / sr
            let f = 150 * exp(-t * 7) + 42 + Double(v) * 8
            phase += 2 * .pi * f / sr
            lp += 0.05 * (noise() - lp)
            out[i] = Float(sin(phase) * exp(-t * 9)) * 0.9 + lp * Float(exp(-t * 14)) * 2.5
        }
        return out
    }

    mutating func whistle(_ v: Int) -> [Float] {
        let dur = 0.95 + Double(v) * 0.2
        let n = frames(dur)
        var out = [Float](repeating: 0, count: n)
        var phase = 0.0, lp: Float = 0
        for i in 0..<n {
            let t = Double(i) / sr, u = t / dur
            let f = (1650 - 950 * pow(u, 1.3)) * (1 + 0.004 * sin(2 * .pi * 7 * t))
            phase += 2 * .pi * f / sr
            lp += 0.2 * (noise() - lp)
            let amp = 0.12 + 0.88 * u * u
            out[i] = Float(sin(phase) * amp) + lp * Float(amp) * 0.15
        }
        return out
    }

    mutating func explosion(duration: Double, bright: Double) -> [Float] {
        let n = frames(duration)
        var out = [Float](repeating: 0, count: n)
        var lp: Float = 0, lp2: Float = 0, phase = 0.0, crackle: Float = 0
        for i in 0..<n {
            let t = Double(i) / sr
            let x = noise()
            let cut = Float((0.16 * exp(-t * 1.8) + 0.008) * bright)
            lp += cut * (x - lp)
            lp2 += 0.06 * (lp - lp2)
            let env = t < 0.004 ? t / 0.004 : exp(-(t - 0.004) * 2.1)
            phase += 2 * .pi * (58 * exp(-t * 0.9) + 22) / sr
            let sub = sin(phase) * exp(-t * 2.6)
            if noise() > 0.9965 { crackle = noise() * 0.8 }
            crackle *= 0.985
            out[i] = (lp2 * 5.5 + lp * 1.5) * Float(env) + Float(sub) * 0.7 + crackle * Float(exp(-t * 2.5))
        }
        return out
    }

    mutating func distant(_ v: Int) -> [Float] {
        let n = frames(3.0)
        var out = [Float](repeating: 0, count: n)
        var lp: Float = 0, lp2: Float = 0
        let onset = 0.02 + Double(v) * 0.03
        for i in 0..<n {
            let t = Double(i) / sr
            lp += 0.012 * (noise() - lp)
            lp2 += 0.03 * (lp - lp2)
            let env = t < onset ? t / onset : exp(-(t - onset) * (1.4 + Double(v) * 0.3))
            out[i] = lp2 * Float(env)
        }
        return out
    }

    mutating func impact(_ v: Int) -> [Float] {
        let n = frames(0.35)
        var out = [Float](repeating: 0, count: n)
        var lp: Float = 0, phase = 0.0
        for i in 0..<n {
            let t = Double(i) / sr
            lp += Float(0.04 + Double(v) * 0.015) * (noise() - lp)
            phase += 2 * .pi * (95 - 40 * t) / sr
            out[i] = lp * Float(exp(-t * 16)) * 3 + Float(sin(phase) * exp(-t * 22)) * 0.6
        }
        return out
    }

    mutating func dice(_ v: Int) -> [Float] {
        let n = frames(0.85)
        var out = [Float](repeating: 0, count: n)
        var t0 = 0.0, amp: Float = 1, gap = 0.035
        let clicks = 9 + v * 2
        for _ in 0..<clicks {
            let start = frames(t0)
            let f1 = uniform(1700...3300), f2 = uniform(520...760)
            for j in 0..<frames(0.05) where start + j < n {
                let t = Double(j) / sr
                let tone = sin(2 * .pi * f1 * t) * exp(-t * 380) + sin(2 * .pi * f2 * t) * exp(-t * 140) * 0.5
                out[start + j] += (Float(tone) + noise() * Float(exp(-t * 900)) * 0.6) * amp
            }
            t0 += gap * uniform(0.7...1.3)
            gap *= 1.12
            amp *= 0.86
        }
        return out
    }

    mutating func cardFlip() -> [Float] {
        let dur = 0.16
        let n = frames(dur)
        var out = [Float](repeating: 0, count: n)
        var lp: Float = 0, lp2: Float = 0
        for i in 0..<n {
            let t = Double(i) / sr
            lp += 0.35 * (noise() - lp)
            lp2 += 0.04 * (lp - lp2)
            let env = pow(sin(.pi * t / dur), 2)
            out[i] = (lp - lp2) * Float(env)
        }
        return out
    }

    mutating func cardPlay() -> [Float] {
        let n = frames(0.25)
        var out = [Float](repeating: 0, count: n)
        var lp: Float = 0
        for i in 0..<n {
            let t = Double(i) / sr
            lp += 0.22 * (noise() - lp)
            out[i] = lp * Float(exp(-t * 38)) * 2 + Float(sin(2 * .pi * 92 * t) * exp(-t * 26)) * 0.5
        }
        return out
    }

    func bell() -> [Float] {
        let n = frames(1.8)
        let partials: [(Double, Double, Double)] = [(1, 1, 2.0), (2.0, 0.5, 2.8), (2.76, 0.35, 3.6), (5.4, 0.15, 5.5)]
        let base = 784.0
        var out = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let t = Double(i) / sr
            var x = 0.0
            for (ratio, amp, decay) in partials { x += sin(2 * .pi * base * ratio * t) * amp * exp(-t * decay) }
            out[i] = Float(x * min(1, t / 0.003))
        }
        return out
    }

    /// A short original rising call for victory.
    func bugle() -> [Float] {
        let notes: [(Double, Double)] = [(392, 0.17), (523.25, 0.17), (659.25, 0.17), (783.99, 0.42), (659.25, 0.17), (783.99, 0.9)]
        var out: [Float] = []
        for (f, d) in notes {
            let n = frames(d)
            for i in 0..<n {
                let t = Double(i) / sr
                let vib = d > 0.4 ? 1 + 0.004 * sin(2 * .pi * 5.5 * max(0, t - 0.15)) : 1
                var x = 0.0
                for h in 1...6 { x += sin(2 * .pi * f * vib * Double(h) * t) / pow(Double(h), 0.85) }
                let env = min(1, t / 0.015) * min(1, (d - t) / 0.04)
                out.append(Float(x * env))
            }
        }
        return out
    }

    func click() -> [Float] {
        (0..<frames(0.04)).map { i in
            let t = Double(i) / sr
            return Float(sin(2 * .pi * 1400 * t) * exp(-t * 160))
        }
    }
}

private extension SoundFX.Effect {
    /// Relative loudness after normalisation.
    var peak: Float {
        switch self {
        case .explosion: return 0.95
        case .rifle, .machineGun, .mortarLaunch: return 0.7
        case .whistle: return 0.35
        case .distantBoom: return 0.8
        case .impact: return 0.6
        case .diceRattle: return 0.45
        case .cardFlip, .click: return 0.3
        case .cardPlay: return 0.5
        case .medal: return 0.45
        case .bugle: return 0.4
        }
    }
}
