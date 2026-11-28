import CoreHaptics

// iPhoneを振動させる。Pythonの haptics モジュールから使う
@MainActor
final class Haptics {
    static let supported = CHHapticEngine.capabilitiesForHardware().supportsHaptics

    private var engine: CHHapticEngine?
    private var player: CHHapticPatternPlayer?

    // 1つの振動は [始める時刻(秒), 長さ(秒), 強さ, するどさ]。長さが0なら「トン」という短い振動
    func play(_ steps: [[Double]]) throws {
        guard Haptics.supported else { return }
        stop()
        let events: [CHHapticEvent] = steps.compactMap { step in
            guard step.count == 4 else { return nil }
            let parameters = [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(step[2])),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(step[3])),
            ]
            if step[1] > 0 {
                return CHHapticEvent(eventType: .hapticContinuous, parameters: parameters,
                                     relativeTime: step[0], duration: step[1])
            }
            return CHHapticEvent(eventType: .hapticTransient, parameters: parameters,
                                 relativeTime: step[0])
        }
        if events.isEmpty { return }
        do {
            try start(events)
        } catch {
            // 振動の仕組みが止まっていたときは、作り直してもう一度だけ試す
            engine = nil
            try start(events)
        }
    }

    func stop() {
        try? player?.stop(atTime: CHHapticTimeImmediate)
        player = nil
    }

    private func start(_ events: [CHHapticEvent]) throws {
        let current: CHHapticEngine
        if let engine {
            current = engine
        } else {
            current = try CHHapticEngine()
            current.playsHapticsOnly = true   // 音は止めない
            engine = current
        }
        try current.start()
        let next = try current.makePlayer(with: CHHapticPattern(events: events, parameters: []))
        try next.start(atTime: CHHapticTimeImmediate)
        player = next
    }
}
