import Foundation

enum WatchStatus: String, Codable, CaseIterable {
    case pending = "PENDING"
    case watching = "WATCHING"
    case completed = "COMPLETED"
}

struct WatchlistEntry: Identifiable, Codable, Hashable {
    var id: Int { mediaId }
    var localId: Int64 = 0
    var mediaId: Int = 0
    var title: String = ""
    var posterPath: String? = nil
    var mediaType: String = "movie"
    var status: WatchStatus = .pending
    var userRating: Float? = nil
    var dateAdded: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    var episodesWatched: Int = 0
    var totalEpisodes: Int = 0

    var progressPercentage: Double {
        WatchlistRules.calculateEpisodeProgress(episodesWatched: episodesWatched, totalEpisodes: totalEpisodes)
    }
}

enum WatchlistRules {
    static func calculateEpisodeProgress(episodesWatched: Int, totalEpisodes: Int) -> Double {
        guard totalEpisodes > 0 else { return 0.0 }
        let ratio = Double(episodesWatched) / Double(totalEpisodes) * 100.0
        return min(100.0, max(0.0, ratio))
    }

    static func calculatePlaybackProgress(positionMs: Int64, durationMs: Int64) -> Double {
        guard durationMs > 0 else { return 0.0 }
        let ratio = Double(positionMs) / Double(durationMs) * 100.0
        return min(100.0, max(0.0, ratio))
    }

    static func deduplicateEntries(_ entries: [WatchlistEntry]) -> [WatchlistEntry] {
        var seen = Set<Int>()
        return entries.filter { seen.insert($0.mediaId).inserted }
    }

    static func filterEntries(
        _ entries: [WatchlistEntry],
        filterType: String = "Todo",
        filterStatus: WatchStatus? = nil
    ) -> [WatchlistEntry] {
        entries.filter { entry in
            let matchesType: Bool
            switch filterType {
            case "Películas": matchesType = entry.mediaType == "movie"
            case "Series": matchesType = entry.mediaType == "serie" || entry.mediaType == "tv"
            default: matchesType = true
            }
            let matchesStatus = filterStatus == nil || entry.status == filterStatus
            return matchesType && matchesStatus
        }
    }
}
