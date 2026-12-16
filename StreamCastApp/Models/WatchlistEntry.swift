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

    /**
     * Calcula el porcentaje de episodios completados de esta entrada aplicando las reglas de WatchlistRules.
     *
     * @return Porcentaje completado entre 0.0 y 100.0.
     */
    var progressPercentage: Double {
        WatchlistRules.calculateEpisodeProgress(episodesWatched: episodesWatched, totalEpisodes: totalEpisodes)
    }
}

enum WatchlistRules {
    /**
     * Calcula el porcentaje de progreso de episodios vistos de una serie acotado entre 0 y 100.
     *
     * @param episodesWatched Cantidad de episodios vistos por el usuario.
     * @param totalEpisodes Número total de episodios disponibles en la serie.
     * @return Porcentaje completado entre 0.0 y 100.0.
     */
    static func calculateEpisodeProgress(episodesWatched: Int, totalEpisodes: Int) -> Double {
        guard totalEpisodes > 0 else { return 0.0 }
        let ratio = Double(episodesWatched) / Double(totalEpisodes) * 100.0
        return min(100.0, max(0.0, ratio))
    }

    /**
     * Calcula el porcentaje de reproducción de un vídeo en milisegundos acotado entre 0 y 100.
     *
     * @param positionMs Posición actual de reproducción en milisegundos.
     * @param durationMs Duración total del vídeo en milisegundos.
     * @return Porcentaje reproducido entre 0.0 y 100.0.
     */
    static func calculatePlaybackProgress(positionMs: Int64, durationMs: Int64) -> Double {
        guard durationMs > 0 else { return 0.0 }
        let ratio = Double(positionMs) / Double(durationMs) * 100.0
        return min(100.0, max(0.0, ratio))
    }

    /**
     * Elimina entradas duplicadas de la lista de seguimiento conservando la primera aparición por mediaId.
     *
     * @param entries Arreglo original de WatchlistEntry.
     * @return Arreglo filtrado sin duplicados por mediaId.
     */
    static func deduplicateEntries(_ entries: [WatchlistEntry]) -> [WatchlistEntry] {
        var seen = Set<Int>()
        return entries.filter { seen.insert($0.mediaId).inserted }
    }

    /**
     * Filtra entradas de la lista de seguimiento según tipo de contenido y estado de visualización.
     *
     * @param entries Arreglo de entradas WatchlistEntry a filtrar.
     * @param filterType Filtro de tipo ("Todo", "Películas" o "Series").
     * @param filterStatus Estado opcional WatchStatus por el que filtrar (nil para incluir todos).
     * @return Arreglo de entradas que cumplen los criterios especificados.
     */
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
