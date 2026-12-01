import Foundation

struct PracticeLibrary: Codable, Equatable {
    var sessions: [PracticeSession] = []
    var selectedSessionID: UUID?

    var selectedSession: PracticeSession? {
        sessions.first { $0.id == selectedSessionID }
    }
}

struct PracticeSession: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var title: String
    var originalFileName: String
    var audioFileName: String
    var duration: TimeInterval
    var importedAt: Date = Date()
    var transcript: String = ""
    var takes: [VoiceTake] = []
}

struct VoiceTake: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var fileName: String
    var recordedAt: Date = Date()
    var duration: TimeInterval
    var referenceStartTime: TimeInterval
    var referenceRate: Double
    var recordedWithReference: Bool
}

enum PlaybackMath {
    static let rates: [Double] = [0.5, 0.75, 1, 1.25, 1.5, 2]

    static func clampedTime(_ time: TimeInterval, duration: TimeInterval) -> TimeInterval {
        guard time.isFinite, duration.isFinite, duration > 0 else { return 0 }
        return min(max(time, 0), duration)
    }

    static func timeLabel(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0:00" }
        let total = Int(min(seconds.rounded(.down), Double(Int.max / 2)))
        if total >= 3_600 {
            return String(format: "%d:%02d:%02d", total / 3_600, (total / 60) % 60, total % 60)
        }
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    static func rateLabel(_ rate: Double) -> String {
        rate.formatted(.number.precision(.fractionLength(0...2))) + "×"
    }
}

