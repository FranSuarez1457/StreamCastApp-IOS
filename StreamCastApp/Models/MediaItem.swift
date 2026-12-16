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

    /**
     * Indica si el elemento corresponde a una serie de televisión tras normalizar su tipo.
     *
     * @return true si es serie; false si es película.
     */
    var isSeries: Bool {
        Self.normalizeMediaType(type) == "serie"
    }

    /**
     * Indica si el elemento corresponde a una película.
     *
     * @return true si es película; false si es serie.
     */
    var isMovie: Bool {
        !isSeries
    }

    /**
     * Obtiene el identificador numérico de TMDB extrayéndolo de `id` o `link` de forma segura.
     *
     * @return Identificador entero de TMDB o nil si no está disponible.
     */
    var tmdbId: Int? {
        Self.extractTmdbId(from: id) ?? Self.extractTmdbId(from: link)
    }

    /**
     * Clave compuesta única para identificar el elemento en listas SwiftUI evitando colisiones entre películas y series con el mismo ID TMDB
     * y unificando formatos equivalentes ("81188" y "tmdb://movie/81188").
     */
    var uniqueIdentityKey: String {
        let canonical = tmdbId.map(String.init) ?? (!id.isEmpty ? id : (!title.isEmpty ? title : UUID().uuidString))
        return "\(isSeries ? "serie" : "movie")_\(canonical)"
    }

    /**
     * Devuelve el identificador canónico usado en columnas remotas de Supabase (link o media_id).
     */
    var remoteKey: String {
        if let link, !link.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return link.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return id.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /**
     * Normaliza cualquier variante de tipo multimedia proveniente de TMDB, Android o Supabase a "movie" o "serie".
     *
     * @param raw Valor de tipo recibido (por ejemplo, "series", "tv", "SERIE", "película", "MOVIE").
     * @return Cadena normalizada "serie" o "movie".
     */
    static func normalizeMediaType(_ raw: String?) -> String {
        let cleaned = (raw ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        if cleaned == "serie" || cleaned == "series" || cleaned == "tv" || cleaned == "show" || cleaned.contains("serie") {
            return "serie"
        }
        return "movie"
    }

    /**
     * Normaliza una URL de póster o fondo completando rutas relativas de TMDB (que comienzan por "/").
     *
     * @param raw Ruta relativa o URL absoluta de imagen.
     * @return URL absoluta válida o nil si la entrada está vacía.
     */
    static func normalizePosterUrl(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.hasPrefix("/") {
            return "\(Constants.tmdbImageBaseURL)\(trimmed)"
        }
        return trimmed
    }

    /**
     * Extrae de forma segura un identificador numérico TMDB desde formatos puros, rutas TMDB o IDs de episodio,
     * descartando identificadores sintéticos de fila ("row_" o "title:") para evitar redirecciones a películas erróneas.
     *
     * @param raw Cadena candidata a contener un ID TMDB (por ejemplo, "550", "1399_s1_e2", "movie_550" o URL TMDB).
     * @return Identificador numérico TMDB si es válido, o nil si no puede extraerse con seguridad.
     */
    static func extractTmdbId(from raw: String?) -> Int? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // Nunca interpretar claves sintéticas de respaldo ni IDs de IMDb (tt...) como IDs numéricos TMDB
        let lower = trimmed.lowercased()
        if lower.hasPrefix("row_") || lower.hasPrefix("title:") || lower.hasPrefix("tt") {
            return nil
        }

        if let direct = Int(trimmed), direct > 0 {
            return direct
        }

        // Patrones conocidos: "1399_s1_e2", "movie_550", "serie_1399_S1E2", "/movie/550-titulo", "/tv/1399"
        let patterns = [
            #"(?:movie|tv|serie|series)[/_-](\d+)"#,
            #"^(\d+)[_-][sS]\d+"#
        ]
        for pattern in patterns {
            if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
               let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
               match.numberOfRanges > 1,
               let range = Range(match.range(at: 1), in: trimmed),
               let value = Int(trimmed[range]),
               value > 0 {
                return value
            }
        }

        return nil
    }

    /**
     * Comprueba si este elemento coincide con otro mediante su identificador TMDB, link o clave remota.
     *
     * @param other Otro MediaItem con el que comparar identidad.
     * @return true si representan el mismo título; false en caso contrario.
     */
    func matches(_ other: MediaItem) -> Bool {
        if let myTmdb = tmdbId, let otherTmdb = other.tmdbId {
            return myTmdb == otherTmdb && isSeries == other.isSeries
        }
        let myKey = remoteKey.lowercased()
        let otherKey = other.remoteKey.lowercased()
        if !myKey.isEmpty && myKey == otherKey {
            return true
        }
        return !id.isEmpty && id == other.id
    }

    /**
     * Crea una instancia de MediaItem representando una película o serie del catálogo.
     *
     * @param id Identificador TMDB o clave única del elemento multimedia.
     * @param title Título principal de la película o serie.
     * @param type Tipo de contenido ("movie" o "serie").
     * @param posterUrl URL del póster vertical.
     * @param backdropUrl URL de la imagen panorámica de fondo.
     * @param year Año de estreno o primera emisión.
     * @param rating Puntuación media formateada (por ejemplo, "8.1").
     * @param info Géneros o información adicional resumida.
     * @param synopsis Sinopsis del contenido.
     * @param link Enlace o identificador remoto asociado opcional.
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
        self.type = Self.normalizeMediaType(type)
        self.posterUrl = Self.normalizePosterUrl(posterUrl)
        self.backdropUrl = Self.normalizePosterUrl(backdropUrl)
        self.year = year
        self.rating = rating
        self.info = info
        self.synopsis = synopsis
        self.link = link
        self.cast = cast
        self.platform = platform
    }
}
