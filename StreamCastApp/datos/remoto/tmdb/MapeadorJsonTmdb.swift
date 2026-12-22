import Foundation

/// Mapeador puro entre respuestas JSON de TMDB, diccionarios de géneros/plataformas ES y modelos ElementoMedia.
enum MapeadorJsonTmdb {
    static let mapaGeneros: [Int: String] = [
        28: "Acción", 12: "Aventura", 16: "Animación", 35: "Comedia",
        80: "Crimen", 99: "Documental", 18: "Drama", 10751: "Familia",
        14: "Fantasía", 36: "Historia", 27: "Terror", 10402: "Música",
        9648: "Misterio", 10749: "Romance", 878: "Ciencia Ficción",
        10770: "Película de TV", 53: "Suspense", 10752: "Bélica", 37: "Western",
        10759: "Acción y Aventura", 10762: "Infantil", 10763: "Noticias",
        10764: "Reality", 10765: "Ciencia Ficción y Fantasía",
        10766: "Telenovela", 10767: "Talk Show", 10768: "Guerra y Política"
    ]

    /**
     * Convierte el nombre de un género de película en español a su identificador numérico de TMDB.
     *
     * @param nombre Nombre del género seleccionado en la interfaz.
     * @return Identificador TMDB en formato String, o nil si es "Todos los géneros" o no existe.
     */
    static func idGeneroPelicula(para nombre: String) -> String? {
        switch nombre {
        case "Acción": return "28"
        case "Aventura": return "12"
        case "Animación": return "16"
        case "Ciencia Ficción": return "878"
        case "Comedia": return "35"
        case "Crimen": return "80"
        case "Documental": return "99"
        case "Drama": return "18"
        case "Familia": return "10751"
        case "Fantasía": return "14"
        case "Misterio": return "9648"
        case "Romance": return "10749"
        case "Terror": return "27"
        case "Suspense": return "53"
        case "Bélica": return "10752"
        case "Western": return "37"
        default: return nil
        }
    }

    /**
     * Convierte el nombre de un género de serie en español a su identificador numérico de TMDB.
     *
     * @param nombre Nombre del género de TV seleccionado en la interfaz.
     * @return Identificador TMDB en formato String, o nil si no tiene equivalencia.
     */
    static func idGeneroSerie(para nombre: String) -> String? {
        switch nombre {
        case "Acción y Aventura": return "10759"
        case "Animación": return "16"
        case "Ciencia Ficción y Fantasía": return "10765"
        case "Comedia": return "35"
        case "Crimen": return "80"
        case "Documental": return "99"
        case "Drama": return "18"
        case "Familia": return "10751"
        case "Misterio": return "9648"
        case "Telenovela": return "10766"
        case "Western": return "37"
        default: return nil
        }
    }

    /**
     * Mapea el nombre comercial de una plataforma OTT en España a su identificador watch_provider de TMDB.
     *
     * @param nombre Nombre de la plataforma (Netflix, Max, Disney+, Prime Video, etc.).
     * @return Identificador numérico en formato String para TMDB, o nil si es "Todas".
     */
    static func idPlataforma(para nombre: String) -> String? {
        switch nombre {
        case "Netflix": return "8"
        case "Max (HBO)", "Max": return "1899"
        case "Disney+": return "337"
        case "Prime Video": return "119"
        case "Apple TV+": return "350"
        case "SkyShowtime": return "1773"
        case "Movistar+": return "149"
        case "Filmin": return "63"
        default: return nil
        }
    }

    /**
     * Transforma el arreglo "results" de una respuesta JSON de TMDB en una lista de ElementoMedia válidos.
     *
     * @param json Diccionario JSON devuelto por TMDB.
     * @param tipoForzado Tipo forzado opcional ("movie" o "serie") cuando el endpoint no incluye media_type.
     * @return Arreglo de ElementoMedia parseados correctamente.
     */
    static func parsearListaMultimedia(_ json: [String: Any], tipoForzado: String? = nil) -> [ElementoMedia] {
        guard let resultados = json["results"] as? [[String: Any]] else { return [] }
        return resultados.compactMap { parsearElementoUnico($0, tipoForzado: tipoForzado) }
    }

    /**
     * Convierte un diccionario JSON individual de TMDB en un ElementoMedia descartando personas y elementos sin póster.
     *
     * @param diccionario Diccionario JSON correspondiente a una película o serie.
     * @param tipoForzado Tipo de medio forzado opcional ("movie" o "serie").
     * @return Instancia ElementoMedia construida, o nil si el elemento no cumple los requisitos mínimos.
     */
    static func parsearElementoUnico(_ diccionario: [String: Any], tipoForzado: String? = nil) -> ElementoMedia? {
        if let tipoMedio = diccionario["media_type"] as? String, tipoMedio == "person" {
            return nil
        }
        guard let rutaPoster = diccionario["poster_path"] as? String, !rutaPoster.isEmpty else {
            return nil
        }
        guard let idCrudo = diccionario["id"] as? Int else { return nil }

        let tipoCrudo = tipoForzado ?? (diccionario["media_type"] as? String == "tv" ? "serie" : "movie")
        let titulo = (diccionario["title"] as? String) ?? (diccionario["name"] as? String) ?? "Sin título"
        let rutaFondo = diccionario["backdrop_path"] as? String
        let cadenaFecha = (diccionario["release_date"] as? String) ?? (diccionario["first_air_date"] as? String) ?? ""
        let anio = String(cadenaFecha.prefix(4))
        let notaMedia = diccionario["vote_average"] as? Double ?? 0.0
        let valoracion = notaMedia > 0 ? formatearValoracionLocal(notaMedia) : nil
        let sinopsis = diccionario["overview"] as? String

        let idsGeneros = (diccionario["genre_ids"] as? [Int]) ?? []
        let nombresGeneros = idsGeneros.compactMap { mapaGeneros[$0].map { GestorIdioma.textoSincrono($0) } }.prefix(3).joined(separator: " • ")

        return ElementoMedia(
            id: "\(idCrudo)",
            titulo: titulo,
            tipo: tipoCrudo,
            urlPoster: "\(Constantes.urlBaseImagenTmdb)\(rutaPoster)",
            urlFondo: rutaFondo.map { "\(Constantes.urlBaseFondoTmdb)\($0)" },
            anio: anio.isEmpty ? nil : anio,
            valoracion: valoracion,
            informacion: nombresGeneros.isEmpty ? nil : nombresGeneros,
            sinopsis: sinopsis,
            enlace: "\(idCrudo)"
        )
    }

    /**
     * Formatea una valoración numérica decimal adaptando el separador decimal al idioma activo ("8,4" en ES o "8.4" en EN).
     *
     * @param nota Nota media de TMDB (0.0 a 10.0).
     * @return Cadena numérica formateada según el Locale vigente.
     */
    static func formatearValoracionLocal(_ nota: Double) -> String {
        let codigo = GestorIdioma.codigoTmdbActual().hasPrefix("en") ? "en_US" : "es_ES"
        let formateador = NumberFormatter()
        formateador.locale = Locale(identifier: codigo)
        formateador.numberStyle = .decimal
        formateador.minimumFractionDigits = 1
        formateador.maximumFractionDigits = 1
        return formateador.string(from: NSNumber(value: nota)) ?? String(format: "%.1f", nota)
    }
}
