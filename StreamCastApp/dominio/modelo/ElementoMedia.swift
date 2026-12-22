import Foundation

/// Alias de compatibilidad hacia ElementoMedia.
typealias ElementoMultimedia = ElementoMedia

/// Modelo central de película o serie en toda la aplicación con normalización de tipo, póster e ID TMDB.
struct ElementoMedia: Identifiable, Codable, Hashable {
    var id: String
    var titulo: String
    var tipo: String // "movie" o "serie"
    var urlPoster: String?
    var urlFondo: String?
    var anio: String?
    var valoracion: String?
    var informacion: String?
    var sinopsis: String?
    var enlace: String?
    var reparto: [String]?
    var plataforma: String?

    /// Claves JSON compatibles con las cachés ya guardadas en el dispositivo.
    private enum CodingKeys: String, CodingKey {
        case id
        case titulo = "title"
        case tipo = "type"
        case urlPoster = "posterUrl"
        case urlFondo = "backdropUrl"
        case anio = "year"
        case valoracion = "rating"
        case informacion = "info"
        case sinopsis = "synopsis"
        case enlace = "link"
        case reparto = "cast"
        case plataforma = "platform"
    }

    /**
     * Indica si el elemento corresponde a una serie de televisión tras normalizar su tipo.
     *
     * @return true si es serie; false si es película.
     */
    var esSerie: Bool {
        Self.normalizarTipoMedio(tipo) == "serie"
    }

    /**
     * Indica si el elemento corresponde a una película.
     *
     * @return true si es película; false si es serie.
     */
    var esPelicula: Bool {
        !esSerie
    }

    /**
     * Obtiene el identificador numérico de TMDB extrayéndolo de `id` o `enlace` de forma segura.
     *
     * @return Identificador entero de TMDB o nil si no está disponible.
     */
    var idTmdb: Int? {
        Self.extraerIdTmdb(desde: id) ?? Self.extraerIdTmdb(desde: enlace)
    }

    /**
     * Clave compuesta única para identificar el elemento en listas SwiftUI evitando colisiones entre películas y series
     * y unificando formatos equivalentes ("81188" y "tmdb://movie/81188").
     *
     * @return Clave de identidad única en formato "movie_<id>" o "serie_<id>".
     */
    var claveIdentidadUnica: String {
        let canonico = idTmdb.map(String.init) ?? (!id.isEmpty ? id : (!titulo.isEmpty ? titulo : UUID().uuidString))
        return "\(esSerie ? "serie" : "movie")_\(canonico)"
    }

    /**
     * Devuelve el identificador canónico usado en columnas remotas de Supabase (link o media_id).
     *
     * @return Identificador no vacío listo para consultas remotas.
     */
    var claveRemota: String {
        if let enlace, !enlace.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return enlace.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return id.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return titulo.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /**
     * Normaliza cualquier variante de tipo multimedia proveniente de TMDB, Android o Supabase a "movie" o "serie".
     *
     * @param valorCrudo Valor de tipo recibido (por ejemplo, "series", "tv", "SERIE", "película", "MOVIE").
     * @return Cadena normalizada "serie" o "movie".
     */
    static func normalizarTipoMedio(_ valorCrudo: String?) -> String {
        let limpio = (valorCrudo ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        if limpio == "serie" || limpio == "series" || limpio == "tv" || limpio == "show" || limpio.contains("serie") {
            return "serie"
        }
        return "movie"
    }

    /**
     * Normaliza una URL de póster o fondo completando rutas relativas de TMDB (que comienzan por "/").
     *
     * @param valorCrudo Ruta relativa o URL absoluta de imagen.
     * @return URL absoluta válida o nil si la entrada está vacía.
     */
    static func normalizarUrlPoster(_ valorCrudo: String?) -> String? {
        guard let valorCrudo else { return nil }
        let limpio = valorCrudo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpio.isEmpty else { return nil }
        if limpio.hasPrefix("/") {
            return "\(Constantes.urlBaseImagenTmdb)\(limpio)"
        }
        return limpio
    }

    /**
     * Extrae de forma segura un identificador numérico TMDB desde formatos puros, URIs `tmdb://` o IDs de episodio,
     * descartando identificadores sintéticos de fila para evitar redirecciones a películas erróneas.
     *
     * @param valorCrudo Cadena candidata a contener un ID TMDB.
     * @return Identificador numérico TMDB si es válido, o nil si no puede extraerse con seguridad.
     */
    static func extraerIdTmdb(desde valorCrudo: String?) -> Int? {
        guard let valorCrudo else { return nil }
        let limpio = valorCrudo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpio.isEmpty else { return nil }

        let minusculas = limpio.lowercased()
        if minusculas.hasPrefix("row_") || minusculas.hasPrefix("title:") || minusculas.hasPrefix("tt") {
            return nil
        }

        if let directo = Int(limpio), directo > 0 {
            return directo
        }

        let patrones = [
            #"(?:movie|tv|serie|series)[/_-](\d+)"#,
            #"^(\d+)[_-][sS]\d+"#
        ]
        for patron in patrones {
            if let regex = try? NSRegularExpression(pattern: patron, options: .caseInsensitive),
               let coincidencia = regex.firstMatch(in: limpio, range: NSRange(limpio.startIndex..., in: limpio)),
               coincidencia.numberOfRanges > 1,
               let rango = Range(coincidencia.range(at: 1), in: limpio),
               let valor = Int(limpio[rango]),
               valor > 0 {
                return valor
            }
        }
        return nil
    }

    /**
     * Comprueba si este elemento coincide con otro mediante su identificador TMDB, enlace o clave remota.
     *
     * @param otro Otro ElementoMultimedia con el que comparar identidad.
     * @return true si representan el mismo título; false en caso contrario.
     */
    func coincideCon(_ otro: ElementoMultimedia) -> Bool {
        if let miTmdb = idTmdb, let otroTmdb = otro.idTmdb {
            return miTmdb == otroTmdb && esSerie == otro.esSerie
        }
        let miClave = claveRemota.lowercased()
        let otraClave = otro.claveRemota.lowercased()
        if !miClave.isEmpty && miClave == otraClave {
            return true
        }
        return !id.isEmpty && id == otro.id
    }

    /**
     * Crea una instancia de ElementoMultimedia representando una película o serie del catálogo.
     *
     * @param id Identificador TMDB o clave única del elemento multimedia.
     * @param titulo Título principal de la película o serie.
     * @param tipo Tipo de contenido ("movie" o "serie").
     * @param urlPoster URL del póster vertical.
     * @param urlFondo URL de la imagen panorámica de fondo.
     * @param anio Año de estreno o primera emisión.
     * @param valoracion Puntuación media formateada (por ejemplo, "8.1").
     * @param informacion Géneros o información resumida.
     * @param sinopsis Sinopsis del contenido.
     * @param enlace Enlace o identificador remoto asociado opcional.
     * @param reparto Lista opcional de nombres del reparto.
     * @param plataforma Nombre opcional de la plataforma de streaming.
     */
    init(
        id: String = UUID().uuidString,
        titulo: String = "",
        tipo: String = "movie",
        urlPoster: String? = nil,
        urlFondo: String? = nil,
        anio: String? = nil,
        valoracion: String? = nil,
        informacion: String? = nil,
        sinopsis: String? = nil,
        enlace: String? = nil,
        reparto: [String]? = nil,
        plataforma: String? = nil
    ) {
        self.id = id
        self.titulo = titulo
        self.tipo = Self.normalizarTipoMedio(tipo)
        self.urlPoster = Self.normalizarUrlPoster(urlPoster)
        self.urlFondo = Self.normalizarUrlPoster(urlFondo)
        self.anio = anio
        self.valoracion = valoracion
        self.informacion = informacion
        self.sinopsis = sinopsis
        self.enlace = enlace
        self.reparto = reparto
        self.plataforma = plataforma
    }
}
