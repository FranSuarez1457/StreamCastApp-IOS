import Foundation

struct MediaItem: Identifiable, Codable, Hashable {
    var id: String
    var title: String
    var type: String // "movie" o "serie"
    var posterUrl: String?
    var backdropUrl: String?
    var year: String?
    var rating: String?
    var info: String?
    var synopsis: String?
    var link: String?
    var cast: [String]?
    var platform: String?

    var isMovie: Bool {
        type.lowercased() == "movie"
    }

    var isSeries: Bool {
        type.lowercased() == "serie" || type.lowercased() == "tv"
    }

    var tmdbId: Int? {
        Int(id)
    }

    /**
     * Crea una instancia de MediaItem representando una película o serie del catálogo.
     *
     * @param id Identificador TMDB o UUID del elemento multimedia.
     * @param title Título principal de la película o serie.
     * @param type Tipo de contenido ("movie" o "serie").
     * @param posterUrl URL del póster vertical.
     * @param backdropUrl URL de la imagen panorámica de fondo.
     * @param year Año de estreno o primera emisión.
     * @param rating Puntuación media formateada (por ejemplo, "8.1").
     * @param info Géneros o información adicional resumida.
     * @param synopsis Sinopsis del contenido.
     * @param link Enlace asociado opcional.
     * @param cast Lista opcional de nombres del reparto.
     * @param platform Nombre opcional de la plataforma de streaming.
     */
    init(
        id: String = UUID().uuidString,
        title: String = "",
        type: String = "movie",
        posterUrl: String? = nil,
        backdropUrl: String? = nil,
        year: String? = nil,
        rating: String? = nil,
        info: String? = nil,
        synopsis: String? = nil,
        link: String? = nil,
        cast: [String]? = nil,
        platform: String? = nil
    ) {
        self.id = id
        self.title = title
        self.type = type
        self.posterUrl = posterUrl
        self.backdropUrl = backdropUrl
        self.year = year
        self.rating = rating
        self.info = info
        self.synopsis = synopsis
        self.link = link
        self.cast = cast
        self.platform = platform
    }
}
