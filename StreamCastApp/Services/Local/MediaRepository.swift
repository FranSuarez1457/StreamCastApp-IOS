import Foundation

@MainActor
final class MediaRepository {
    static let shared = MediaRepository()

    private let tmdb = TmdbClient.shared
    private let supabase = SupabaseClient.shared
    private let local = LocalStorageStore.shared

    private init() {}

    // MARK: - Progreso y Continuar Viendo
    func saveDetailedProgress(
        mediaId: String,
        title: String,
        posterUrl: String,
        videoUrl: String,
        mediaType: String,
        positionMs: Int64,
        durationMs: Int64,
        season: Int? = nil,
        episode: Int? = nil
    ) async {
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let minute = Int(positionMs / 60_000)

        var entity = local.getMedia(byId: mediaId) ?? LocalMediaEntity(mediaId: mediaId)
        entity.title = title
        entity.posterUrl = posterUrl
        entity.videoUrl = videoUrl
        entity.type = mediaType
        entity.currentPositionMs = positionMs
        entity.durationMs = durationMs
        entity.currentMinute = minute
        entity.lastWatchedTimestamp = now
        local.upsertMedia(entity)

        let record = ContinueWatchingRecord(
            mediaId: mediaId,
            title: title,
            posterUrl: posterUrl,
            videoUrl: videoUrl,
            mediaType: mediaType,
            currentPositionMs: positionMs,
            durationMs: durationMs,
            currentMinute: minute,
            season: season,
            episode: episode,
            lastWatchedTimestamp: now
        )
        try? await supabase.saveContinueWatching(record)
    }

    func removeFromContinueWatching(mediaId: String) async {
        local.removeFromContinueWatching(mediaId: mediaId)
        try? await supabase.removeContinueWatching(mediaId: mediaId)
    }

    func getContinueWatchingMerged() async -> [LocalMediaEntity] {
        var localMap = Dictionary(uniqueKeysWithValues: local.getContinueWatchingList().map { ($0.mediaId, $0) })

        if let remote = try? await supabase.getContinueWatching() {
            for rec in remote {
                let existing = localMap[rec.mediaId]
                if existing == nil || rec.lastWatchedTimestamp > (existing?.lastWatchedTimestamp ?? 0) {
                    let merged = LocalMediaEntity(
                        mediaId: rec.mediaId,
                        type: rec.mediaType,
                        title: rec.title,
                        posterUrl: rec.posterUrl,
                        videoUrl: rec.videoUrl,
                        currentPositionMs: rec.currentPositionMs,
                        durationMs: rec.durationMs,
                        currentMinute: rec.currentMinute,
                        isWatched: false,
                        isSaved: false,
                        lastWatchedTimestamp: rec.lastWatchedTimestamp
                    )
                    local.upsertMedia(merged)
                    localMap[rec.mediaId] = merged
                }
            }
        }

        return localMap.values
            .filter { !$0.isWatched && ($0.currentPositionMs > 5000 || $0.currentMinute > 0) }
            .sorted { $0.lastWatchedTimestamp > $1.lastWatchedTimestamp }
    }

    func markAsWatched(item: MediaItem) async {
        var entity = local.getMedia(byId: item.id) ?? LocalMediaEntity(mediaId: item.id)
        entity.isWatched = true
        entity.currentPositionMs = 0
        entity.currentMinute = 0
        local.upsertMedia(entity)

        try? await supabase.addWatched(item)
        try? await supabase.removeContinueWatching(mediaId: item.id)
    }
}
