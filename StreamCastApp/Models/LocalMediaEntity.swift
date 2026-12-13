import Foundation

struct LocalMediaEntity: Identifiable, Codable, Hashable {
    var id: String { mediaId }
    var mediaId: String
    var type: String?
    var title: String?
    var posterUrl: String?
    var videoUrl: String?
    var currentPositionMs: Int64 = 0
    var durationMs: Int64 = 0
    var currentMinute: Int = 0
    var isWatched: Bool = false
    var isSaved: Bool = false
    var lastWatchedTimestamp: Int64 = Int64(Date().timeIntervalSince1970 * 1000)

    var progressFraction: Double {
        guard durationMs > 0 else { return 0 }
        return min(1.0, max(0.0, Double(currentPositionMs) / Double(durationMs)))
    }

    var remainingMinutesText: String {
        guard durationMs > currentPositionMs else { return "" }
        let remainingMin = Int((durationMs - currentPositionMs) / 60_000)
        return remainingMin > 0 ? "\(remainingMin) min restantes" : "< 1 min"
    }
}
