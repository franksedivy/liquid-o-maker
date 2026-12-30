import Foundation

struct LatteSettings: Codable, Equatable {
    var fill: Float = 0.76
    var milk: Float = 0.58
    var foam: Float = 0.55
    var motion: Float = 0.5
    var speed: Double = 1
    var seed: Float = 7
}

/// Accumulates simulation time without jumps when playback speed or pause changes.
struct PlaybackClock {
    private(set) var elapsed: Double = 0
    private var previous: Double?

    mutating func tick(now: Double, playing: Bool, speed: Double) {
        defer { previous = now }
        guard let previous else { return }
        if playing { elapsed += min(max(now - previous, 0), 0.1) * max(speed, 0) }
    }

    mutating func synchronize(now: Double) { previous = now }

    mutating func restart() {
        elapsed = 0
        previous = nil
    }
}
