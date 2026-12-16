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
     * Guarda el progreso detallado de reproducción vinculado exclusivamente a la cuenta activa, tanto en caché local por cuenta como en Supabase.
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
        guard let uid = supabase.userId, !uid.isEmpty else { return }

        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let minute = Int(positionMs / 60_000)
        let normalizedType = MediaItem.normalizeMediaType(mediaType)
        let normalizedPoster = MediaItem.normalizePosterUrl(posterUrl) ?? ""

        var entity = local.getMedia(byId: mediaId, for: uid) ?? LocalMediaEntity(mediaId: mediaId)
        entity.title = title
        entity.posterUrl = normalizedPoster
        entity.videoUrl = videoUrl
        entity.type = normalizedType
        entity.currentPositionMs = positionMs
        entity.durationMs = durationMs
        entity.currentMinute = minute
        entity.season = season
        entity.episode = episode
        entity.isWatched = false
        entity.lastWatchedTimestamp = now
        local.upsertMedia(entity, for: uid)

        let record = ContinueWatchingRecord(
            mediaId: mediaId,
            title: title,
            posterUrl: normalizedPoster,
            videoUrl: videoUrl,
            mediaType: normalizedType,
            currentPositionMs: positionMs,
            durationMs: durationMs,
            currentMinute: minute,
            season: season,
            episode: episode,
            lastWatchedTimestamp: now
        )
        do {
            try await supabase.saveContinueWatching(record)
        } catch {
            print("[MediaRepository] Error guardando progreso en Supabase: \(error.localizedDescription)")
        }
    }

    /**
     * Elimina un título de la sección "Continuar viendo" de la cuenta activa tanto en caché local como en Supabase.
     *
     * @param mediaId Identificador del contenido a retirar.
     */
    func removeFromContinueWatching(mediaId: String) async {
        guard let uid = supabase.userId, !uid.isEmpty else { return }
        local.removeFromContinueWatching(mediaId: mediaId, for: uid)
        do {
            try await supabase.removeContinueWatching(mediaId: mediaId)
        } catch {
            print("[MediaRepository] Error eliminando continuar viendo en Supabase: \(error.localizedDescription)")
        }
    }

    /**
     * Obtiene y sincroniza los registros de "Continuar viendo" ligados a la cuenta activa usando Supabase como fuente de verdad
     * multi-dispositivo (purgando elementos eliminados en otros dispositivos) y usando la caché local de esa cuenta solo sin conexión.
     *
     * @return Arreglo sincronizado de LocalMediaEntity de la cuenta actual ordenado por última visualización descendente.
     */
    func getContinueWatchingMerged() async -> [LocalMediaEntity] {
        guard let uid = supabase.userId, !uid.isEmpty else {
            return []
        }

        do {
            let remote = try await supabase.getContinueWatching()
            var syncedMap: [String: LocalMediaEntity] = [:]

            for rec in remote {
                let entity = LocalMediaEntity(
                    mediaId: rec.mediaId,
                    type: MediaItem.normalizeMediaType(rec.mediaType),
                    title: rec.title,
                    posterUrl: MediaItem.normalizePosterUrl(rec.posterUrl),
                    videoUrl: rec.videoUrl,
                    currentPositionMs: rec.currentPositionMs,
                    durationMs: rec.durationMs,
                    currentMinute: rec.currentMinute,
                    season: rec.season,
                    episode: rec.episode,
                    isWatched: false,
                    isSaved: false,
                    lastWatchedTimestamp: rec.lastWatchedTimestamp
                )
                syncedMap[rec.mediaId] = entity
            }

            // Reemplazar la caché local de esta cuenta con la fuente de verdad remota
            local.saveMediaEntities(syncedMap, for: uid)

            return syncedMap.values
                .filter { !$0.isWatched && ($0.currentPositionMs > 5000 || $0.currentMinute > 0) }
                .sorted { $0.lastWatchedTimestamp > $1.lastWatchedTimestamp }
        } catch {
            print("[MediaRepository] Error consultando continuar viendo remoto, usando caché local de la cuenta: \(error.localizedDescription)")
            return local.getContinueWatchingList(for: uid)
        }
    }

    /**
     * Recupera la posición guardada en milisegundos para una película o episodio concreto de la cuenta activa,
     * consultando primero la caché local/en memoria y, si no existe o está a cero, comprobando Supabase en directo
     * para recoger el progreso guardado desde otros dispositivos (como Android).
     *
     * @param mediaId Identificador TMDB o enlace del contenido multimedia.
     * @param season Número de temporada opcional (solo para series).
     * @param episode Número de episodio opcional (solo para series).
     * @return Posición de reanudación en milisegundos (0 si no hay progreso previo o si ya estaba al final).
     */
    func getSavedPositionMs(mediaId: String, season: Int? = nil, episode: Int? = nil) async -> Int64 {
        guard let uid = supabase.userId, !uid.isEmpty else { return 0 }
        let targetTmdb = MediaItem.extractTmdbId(from: mediaId)

        /**
         * Comprueba si una entidad local coincide con el identificador TMDB, mediaId y episodio buscados.
         *
         * @param entity Entidad LocalMediaEntity almacenada para la cuenta actual.
         * @return true si corresponde al mismo título y episodio; false en caso contrario.
         */
        func matchesEntity(_ entity: LocalMediaEntity) -> Bool {
            let idMatches: Bool
            if entity.mediaId == mediaId {
                idMatches = true
            } else if let targetTmdb, let entityTmdb = MediaItem.extractTmdbId(from: entity.mediaId) {
                idMatches = (targetTmdb == entityTmdb)
            } else {
                idMatches = false
            }
            guard idMatches else { return false }

            if let season, let episode {
                if let eSeason = entity.season, let eEpisode = entity.episode {
                    return eSeason == season && eEpisode == episode
                }
                return true
            }
            return true
        }

        /**
         * Extrae la posición reanudable en milisegundos descartando valores menores de 4 segundos o ya al final del vídeo.
         *
         * @param entity Entidad LocalMediaEntity cuyo progreso se evalúa.
         * @return Posición en milisegundos válida para reanudar, o 0 si debe empezar desde el principio.
         */
        func usablePosition(from entity: LocalMediaEntity) -> Int64 {
            let rawMs = entity.currentPositionMs > 0 ? entity.currentPositionMs : Int64(entity.currentMinute) * 60_000
            guard rawMs > 4_000 else { return 0 }
            if entity.durationMs > 20_000 && rawMs >= entity.durationMs - 10_000 {
                return 0
            }
            return rawMs
        }

        // 1. Buscar primero en la lista ya sincronizada en HomeState y en el almacén local de la cuenta
        if let fromHome = HomeState.shared.continueWatching.first(where: matchesEntity) {
            let pos = usablePosition(from: fromHome)
            if pos > 0 { return pos }
        }
        if let fromLocal = local.loadMediaEntities(for: uid).values.first(where: matchesEntity) {
            let pos = usablePosition(from: fromLocal)
            if pos > 0 { return pos }
        }

        // 2. Respaldo en directo contra Supabase (útil si el progreso se guardó en Android o antes de entrar a Inicio)
        if let remote = try? await supabase.getContinueWatching() {
            for rec in remote {
                let entity = LocalMediaEntity(
                    mediaId: rec.mediaId,
                    type: MediaItem.normalizeMediaType(rec.mediaType),
                    title: rec.title,
                    posterUrl: MediaItem.normalizePosterUrl(rec.posterUrl),
                    videoUrl: rec.videoUrl,
                    currentPositionMs: rec.currentPositionMs,
                    durationMs: rec.durationMs,
                    currentMinute: rec.currentMinute,
                    season: rec.season,
                    episode: rec.episode,
                    isWatched: false,
                    isSaved: false,
                    lastWatchedTimestamp: rec.lastWatchedTimestamp
                )
                if matchesEntity(entity) {
                    local.upsertMedia(entity, for: uid)
                    let pos = usablePosition(from: entity)
                    if pos > 0 { return pos }
                }
            }
        }

        return 0
    }

    /**
     * Marca un título como visto en la cuenta activa (caché local y Supabase), retirándolo simultáneamente de "Continuar viendo".
     *
     * @param item Elemento MediaItem completado por el usuario.
     * @throws Error si falla el guardado en la tabla watched de Supabase.
     */
    func markAsWatched(item: MediaItem) async throws {
        guard let uid = supabase.userId, !uid.isEmpty else {
            throw URLError(.userAuthenticationRequired)
        }

        try await supabase.addWatched(item)

        let keysToClear = Set([item.id, item.remoteKey, item.tmdbId.map(String.init)].compactMap { $0 }.filter { !$0.isEmpty })
        for key in keysToClear {
            var entity = local.getMedia(byId: key, for: uid) ?? LocalMediaEntity(mediaId: key)
            entity.isWatched = true
            entity.currentPositionMs = 0
            entity.currentMinute = 0
            local.upsertMedia(entity, for: uid)
        }

        try? await supabase.removeContinueWatching(mediaId: item.tmdbId.map(String.init) ?? item.remoteKey)
    }
}
