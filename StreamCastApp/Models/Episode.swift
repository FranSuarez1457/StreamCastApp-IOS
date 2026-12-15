import Foundation

struct Episode: Identifiable, Codable, Hashable {
    var id: String
    var seriesId: String
    var seasonNumber: Int
    var episodeNumber: Int
    var title: String
    var duration: String?
    var imageUrl: String?
    var synopsis: String?

    /**
     * Crea una instancia de Episode con los metadatos de un episodio de serie.
     *
     * @param id Identificador único del episodio (por defecto un UUID).
     * @param seriesId Identificador TMDB de la serie a la que pertenece.
     * @param seasonNumber Número de temporada (empezando en 1).
     * @param episodeNumber Número de episodio dentro de la temporada.
     * @param title Título del episodio.
     * @param duration Duración formateada opcional (por ejemplo, "54 min").
     * @param imageUrl URL de la imagen miniatura del episodio.
     * @param synopsis Resumen argumental del episodio.
     */
    init(
        id: String = UUID().uuidString,
        seriesId: String = "",
        seasonNumber: Int = 1,
        episodeNumber: Int = 1,
        title: String = "",
        duration: String? = nil,
        imageUrl: String? = nil,
        synopsis: String? = nil
    ) {
        self.id = id
        self.seriesId = seriesId
        self.seasonNumber = seasonNumber
        self.episodeNumber = episodeNumber
        self.title = title
        self.duration = duration
        self.imageUrl = imageUrl
        self.synopsis = synopsis
    }
}
