import Foundation

@MainActor
final class MediaRepository {
    static let shared = MediaRepository()

    private let tmdb = TmdbClient.shared
    private let supabase = SupabaseClient.shared
    private let local = LocalStorageStore.shared

    /**
     * Inicializador privado para garantizar el uso del repositorio como singleton.
     */
    private init() {}

    // MARK: - Progreso y Continuar Viendo
    /**
     * Guarda el progreso detallado de reproducción tanto en almacenamiento local como en Supabase.
     *
     * @param mediaId Identificador del contenido multimedia.
     * @param title Título del contenido reproducido.
     * @param posterUrl URL del póster o imagen representativa.
     * @param videoUrl URL del stream reproducido.
     * @param mediaType Tipo de medio ("movie" o "serie").
     * @param positionMs Posición actual de reproducción en milisegundos.
     * @param durationMs Duración total del vídeo en milisegundos.
     * @param season Número de temporada opcional (para series).
     * @param episode Número de episodio opcional (para series).
     */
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

    /**
     * Elimina un título de la sección "Continuar viendo" tanto en local como en Supabase.
     *
     * @param mediaId Identificador del contenido a retirar.
     */
    func removeFromContinueWatching(mediaId: String) async {
        local.removeFromContinueWatching(mediaId: mediaId)
        try? await supabase.removeContinueWatching(mediaId: mediaId)
    }

    /**
     * Obtiene y sincroniza los registros de "Continuar viendo" usando Supabase como fuente de verdad multi-dispositivo
     * cuando hay conexión (eliminando de la caché local los títulos borrados en otros dispositivos) y usando el almacén
     * local como respaldo cuando el dispositivo está sin conexión.
     *
     * @return Arreglo sincronizado de LocalMediaEntity ordenado por última fecha de visualización descendente.
     */
    func getContinueWatchingMerged() async -> [LocalMediaEntity] {
        var localMap = Dictionary(uniqueKeysWithValues: local.getContinueWatchingList().map { ($0.mediaId, $0) })

        if let remote = try? await supabase.getContinueWatching() {
            let remoteIds = Set(remote.map(\.mediaId))
            // Eliminar de la caché local los elementos borrados en otro dispositivo
            for mediaId in localMap.keys where !remoteIds.contains(mediaId) {
                local.removeFromContinueWatching(mediaId: mediaId)
                localMap.removeValue(forKey: mediaId)
            }

            for rec in remote {
                let existing = localMap[rec.mediaId]
                if existing == nil || rec.lastWatchedTimestamp >= (existing?.lastWatchedTimestamp ?? 0) {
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

    /**
     * Marca un título como visto en local y en Supabase, retirándolo simultáneamente de "Continuar viendo".
     *
     * @param item Elemento MediaItem completado por el usuario.
     */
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
