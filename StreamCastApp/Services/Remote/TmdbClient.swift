import Foundation

struct MovieFullDetails {
    let tmdbId: Int
    let synopsis: String
    let genres: String
    let year: String
    let runtimeMinutes: Int
    let rating: String
}

struct SeriesFullDetails {
    let synopsis: String
    let genres: String
    let year: String
    let seasonsCount: Int
    let seasonTitles: [String]
}

final class TmdbClient {
    static let shared = TmdbClient()

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 25
        return URLSession(configuration: config)
    }()

    /**
     * Inicializador privado para garantizar el acceso a TmdbClient mediante el singleton compartido.
     */
    private init() {}

    // MARK: - Géneros TMDB en Español
    private static let genreMap: [Int: String] = [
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
     * @param name Nombre del género seleccionado en la interfaz.
     * @return Identificador TMDB en formato String, o nil si corresponde a "Todos los géneros" o no existe.
     */
    static func movieGenreId(for name: String) -> String? {
        switch name {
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
     * @param name Nombre del género de TV seleccionado en la interfaz.
     * @return Identificador TMDB en formato String, o nil si no tiene equivalencia.
     */
    static func tvGenreId(for name: String) -> String? {
        switch name {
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
     * Mapea el nombre comercial de una plataforma OTT en España a su watch_provider ID en TMDB.
     *
     * @param name Nombre de la plataforma (Netflix, Max, Disney+, Prime Video, etc.).
     * @return Identificador numérico en formato String para TMDB, o nil si es "Todas".
     */
    static func platformId(for name: String) -> String? {
        switch name {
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

    // MARK: - Requests base
    /**
     * Realiza una petición GET a la API v3 de TMDB adjuntando automáticamente la api_key y parseando la respuesta JSON.
     *
     * @param path Ruta del endpoint TMDB (por ejemplo, "/movie/popular").
     * @param queryItems Parámetros de consulta adicionales (idioma, página, filtros).
     * @return Diccionario JSON deserializado con la respuesta del servidor.
     * @throws URLError si la URL es inválida, el código HTTP no es 2xx o el JSON no puede parsearse.
     */
    private func fetchJSON(path: String, queryItems: [URLQueryItem] = []) async throws -> [String: Any] {
        var components = URLComponents(string: "\(Constants.tmdbBaseURL)\(path)")!
        var items = queryItems
        items.append(URLQueryItem(name: "api_key", value: Constants.tmdbApiKey))
        components.queryItems = items

        guard let url = components.url else {
            throw URLError(.badURL)
        }

        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw URLError(.cannotParseResponse)
        }
        return json
    }

    // MARK: - Catálogos y Tendencias
    /**
     * Obtiene las tendencias semanales globales (películas y series) en español para el banner principal.
     *
     * @return Arreglo de MediaItem en tendencia.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func getTrending() async throws -> [MediaItem] {
        let json = try await fetchJSON(
            path: "/trending/all/week",
            queryItems: [URLQueryItem(name: "language", value: "es-ES")]
        )
        return parseMediaList(json)
    }

    /**
     * Obtiene una página del catálogo de películas populares en español desde TMDB.
     *
     * @param page Número de página a solicitar (por defecto 1).
     * @return Arreglo de MediaItem de tipo película.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func getPopularMovies(page: Int = 1) async throws -> [MediaItem] {
        let json = try await fetchJSON(
            path: "/movie/popular",
            queryItems: [
                URLQueryItem(name: "language", value: "es-ES"),
                URLQueryItem(name: "page", value: "\(page)")
            ]
        )
        return parseMediaList(json, forcedType: "movie")
    }

    /**
     * Obtiene una página del catálogo de series populares en español desde TMDB.
     *
     * @param page Número de página a solicitar (por defecto 1).
     * @return Arreglo de MediaItem de tipo serie.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func getPopularSeries(page: Int = 1) async throws -> [MediaItem] {
        let json = try await fetchJSON(
            path: "/tv/popular",
            queryItems: [
                URLQueryItem(name: "language", value: "es-ES"),
                URLQueryItem(name: "page", value: "\(page)")
            ]
        )
        return parseMediaList(json, forcedType: "serie")
    }

    /**
     * Obtiene una página de las películas mejor valoradas ("Joyas Aclamadas") en español desde TMDB.
     *
     * @param page Número de página a solicitar (por defecto 1).
     * @return Arreglo de MediaItem ordenados por valoración.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func getTopRatedMovies(page: Int = 1) async throws -> [MediaItem] {
        let json = try await fetchJSON(
            path: "/movie/top_rated",
            queryItems: [
                URLQueryItem(name: "language", value: "es-ES"),
                URLQueryItem(name: "page", value: "\(page)")
            ]
        )
        return parseMediaList(json, forcedType: "movie")
    }

    /**
     * Obtiene recomendaciones personalizadas en TMDB a partir de una película o serie concreta.
     *
     * @param tmdbId Identificador numérico TMDB del título de referencia.
     * @param isSeries Indica si la referencia es una serie (true) o una película (false).
     * @return Arreglo de MediaItem recomendados.
     * @throws Error de red o parseo si falla la consulta a TMDB.
     */
    func getRecommendations(tmdbId: Int, isSeries: Bool) async throws -> [MediaItem] {
        let endpointType = isSeries ? "tv" : "movie"
        let json = try await fetchJSON(
            path: "/\(endpointType)/\(tmdbId)/recommendations",
            queryItems: [URLQueryItem(name: "language", value: "es-ES")]
        )
        return parseMediaList(json, forcedType: isSeries ? "serie" : "movie")
    }

    /**
     * Obtiene títulos similares en TMDB para una película o serie determinada.
     *
     * @param tmdbId Identificador numérico TMDB del título base.
     * @param isSeries Indica si el contenido base es una serie (true) o película (false).
     * @return Arreglo de MediaItem similares.
     * @throws Error de red o parseo si falla la consulta a TMDB.
     */
    func getSimilar(tmdbId: Int, isSeries: Bool) async throws -> [MediaItem] {
        let endpointType = isSeries ? "tv" : "movie"
        let json = try await fetchJSON(
            path: "/\(endpointType)/\(tmdbId)/similar",
            queryItems: [URLQueryItem(name: "language", value: "es-ES")]
        )
        return parseMediaList(json, forcedType: isSeries ? "serie" : "movie")
    }

    /**
     * Realiza una búsqueda multi-entidad (películas y series) por texto libre en TMDB.
     *
     * @param query Cadena de búsqueda introducida por el usuario.
     * @param page Número de página de resultados (por defecto 1).
     * @return Arreglo paginado de MediaItem coincidentes.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func searchMulti(query: String, page: Int = 1) async throws -> [MediaItem] {
        let json = try await fetchJSON(
            path: "/search/multi",
            queryItems: [
                URLQueryItem(name: "query", value: query),
                URLQueryItem(name: "language", value: "es-ES"),
                URLQueryItem(name: "page", value: "\(page)")
            ]
        )
        return parseMediaList(json)
    }

    // MARK: - Catálogo General con Filtros
    /**
     * Consulta el endpoint /discover de TMDB aplicando filtros combinables de ordenación, género, plataforma ES y festividad.
     *
     * @param type Tipo de catálogo ("movie" o "tv").
     * @param page Número de página a consultar.
     * @param sort Criterio de ordenación ("Populares", "Mejor valoradas", "Más recientes" o "A - Z").
     * @param genreName Nombre del género en español o "Todos los géneros".
     * @param platformName Nombre de la plataforma OTT o "Todas".
     * @param holidayName Temática festiva ("Navidad", "Halloween", "San Valentín", "Verano" o "Todas").
     * @return Arreglo de MediaItem filtrados según los parámetros indicados.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func getGeneralCatalog(
        type: String, // "movie" o "tv"
        page: Int,
        sort: String,
        genreName: String,
        platformName: String,
        holidayName: String
    ) async throws -> [MediaItem] {
        let endpointType = type == "movie" ? "movie" : "tv"
        var queryItems: [URLQueryItem] = [
            URLQueryItem(name: "language", value: "es-ES"),
            URLQueryItem(name: "page", value: "\(page)")
        ]

        let sortBy: String
        switch sort {
        case "Mejor valoradas":
            sortBy = "vote_average.desc"
            queryItems.append(URLQueryItem(name: "vote_count.gte", value: "200"))
        case "Más recientes":
            sortBy = endpointType == "movie" ? "primary_release_date.desc" : "first_air_date.desc"
            queryItems.append(URLQueryItem(name: "vote_count.gte", value: "20"))
        case "A - Z":
            sortBy = endpointType == "movie" ? "title.asc" : "name.asc"
        default:
            sortBy = "popularity.desc"
        }
        queryItems.append(URLQueryItem(name: "sort_by", value: sortBy))

        if genreName != "Todos los géneros" {
            let gid = endpointType == "movie" ? Self.movieGenreId(for: genreName) : Self.tvGenreId(for: genreName)
            if let gid {
                queryItems.append(URLQueryItem(name: "with_genres", value: gid))
            }
        }

        if let pid = Self.platformId(for: platformName) {
            queryItems.append(URLQueryItem(name: "watch_region", value: "ES"))
            queryItems.append(URLQueryItem(name: "with_watch_providers", value: pid))
        }

        switch holidayName {
        case "Navidad":
            queryItems.append(URLQueryItem(name: "with_keywords", value: "207317|65"))
        case "Halloween":
            queryItems.append(URLQueryItem(name: "with_keywords", value: "3335"))
        case "San Valentín":
            queryItems.append(URLQueryItem(name: "with_genres", value: "10749"))
        case "Verano":
            queryItems.append(URLQueryItem(name: "with_keywords", value: "9799|10292"))
        default:
            break
        }

        let json = try await fetchJSON(path: "/discover/\(endpointType)", queryItems: queryItems)
        return parseMediaList(json, forcedType: endpointType == "movie" ? "movie" : "serie")
    }

    // MARK: - Catálogo por Plataforma
    /**
     * Obtiene el catálogo filtrado por una plataforma de streaming concreta en España (región ES).
     *
     * @param providerId Identificador numérico TMDB del proveedor de streaming.
     * @param typeFilter Filtro de tipo ("Todo", "Películas" o "Series").
     * @param genreName Nombre del género en español o "Todos los géneros".
     * @param page Número de página a solicitar.
     * @return Arreglo combinado de MediaItem disponibles en la plataforma seleccionada.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func getFilteredCatalog(
        providerId: Int,
        typeFilter: String, // "Todo", "Películas", "Series"
        genreName: String,
        page: Int
    ) async throws -> [MediaItem] {
        var results: [MediaItem] = []

        if typeFilter == "Todo" || typeFilter == "Películas" {
            var q = [
                URLQueryItem(name: "language", value: "es-ES"),
                URLQueryItem(name: "watch_region", value: "ES"),
                URLQueryItem(name: "with_watch_providers", value: "\(providerId)"),
                URLQueryItem(name: "sort_by", value: "popularity.desc"),
                URLQueryItem(name: "page", value: "\(page)")
            ]
            if let gid = Self.movieGenreId(for: genreName) {
                q.append(URLQueryItem(name: "with_genres", value: gid))
            }
            let json = try await fetchJSON(path: "/discover/movie", queryItems: q)
            results.append(contentsOf: parseMediaList(json, forcedType: "movie"))
        }

        if typeFilter == "Todo" || typeFilter == "Series" {
            var q = [
                URLQueryItem(name: "language", value: "es-ES"),
                URLQueryItem(name: "watch_region", value: "ES"),
                URLQueryItem(name: "with_watch_providers", value: "\(providerId)"),
                URLQueryItem(name: "sort_by", value: "popularity.desc"),
                URLQueryItem(name: "page", value: "\(page)")
            ]
            if let gid = Self.tvGenreId(for: genreName) {
                q.append(URLQueryItem(name: "with_genres", value: gid))
            }
            let json = try await fetchJSON(path: "/discover/tv", queryItems: q)
            results.append(contentsOf: parseMediaList(json, forcedType: "serie"))
        }

        if typeFilter == "Todo" {
            results.shuffle()
        }
        return results
    }

    // MARK: - Colecciones Explorar
    /**
     * Agrega y deduplica los títulos pertenecientes a una colección editorial (sagas, colecciones TMDB, IDs manuales y discover).
     *
     * @param collection Definición ExploreCollection con los IDs de colección, compañías, títulos manuales, géneros o keywords.
     * @param page Número de página para las consultas /discover (en página 1 se incluyen además los títulos curados).
     * @return Arreglo único de MediaItem pertenecientes a la colección.
     * @throws Error de red si ocurre un fallo no controlado.
     */
    func fetchExploreCollection(collection: ExploreCollection, page: Int = 1) async throws -> [MediaItem] {
        var collected: [MediaItem] = []

        if page == 1 {
            // 1. Colecciones oficiales TMDB (/collection/{id})
            for cid in collection.collectionIds {
                if let json = try? await fetchJSON(path: "/collection/\(cid)", queryItems: [URLQueryItem(name: "language", value: "es-ES")]),
                   let parts = json["parts"] as? [[String: Any]] {
                    collected.append(contentsOf: parts.compactMap { parseSingleItem($0, forcedType: "movie") })
                }
            }

            // 2. Películas personalizadas (/movie/{id})
            for mid in collection.customMovieIds {
                if let json = try? await fetchJSON(path: "/movie/\(mid)", queryItems: [URLQueryItem(name: "language", value: "es-ES")]),
                   let item = parseSingleItem(json, forcedType: "movie") {
                    collected.append(item)
                }
            }

            // 3. Series personalizadas (/tv/{id})
            for tid in collection.customTvIds {
                if let json = try? await fetchJSON(path: "/tv/\(tid)", queryItems: [URLQueryItem(name: "language", value: "es-ES")]),
                   let item = parseSingleItem(json, forcedType: "serie") {
                    collected.append(item)
                }
            }
        }

        // 4. Compañías o Géneros/Keywords (/discover/movie y /discover/tv)
        let needsDiscover = !collection.companyIds.isEmpty || !collection.genreIds.isEmpty || !collection.keywordIds.isEmpty
        if needsDiscover {
            var q: [URLQueryItem] = [
                URLQueryItem(name: "language", value: "es-ES"),
                URLQueryItem(name: "sort_by", value: "popularity.desc"),
                URLQueryItem(name: "page", value: "\(page)")
            ]
            if !collection.companyIds.isEmpty {
                q.append(URLQueryItem(name: "with_companies", value: collection.companyIds.map(String.init).joined(separator: "|")))
            }
            if !collection.genreIds.isEmpty {
                q.append(URLQueryItem(name: "with_genres", value: collection.genreIds))
            }
            if !collection.keywordIds.isEmpty {
                q.append(URLQueryItem(name: "with_keywords", value: collection.keywordIds))
            }
            if !collection.withoutGenres.isEmpty {
                q.append(URLQueryItem(name: "without_genres", value: collection.withoutGenres))
            }

            if let movieJson = try? await fetchJSON(path: "/discover/movie", queryItems: q) {
                collected.append(contentsOf: parseMediaList(movieJson, forcedType: "movie"))
            }
            if collection.companyIds.isEmpty, let tvJson = try? await fetchJSON(path: "/discover/tv", queryItems: q) {
                collected.append(contentsOf: parseMediaList(tvJson, forcedType: "serie"))
            }
        }

        var seen = Set<String>()
        return collected.filter { seen.insert($0.uniqueIdentityKey).inserted }
    }

    // MARK: - Detalles de Película y Serie
    /**
     * Obtiene los detalles completos de una película desde TMDB (sinopsis, géneros, año, duración en minutos y nota media).
     *
     * @param tmdbId Identificador numérico TMDB de la película.
     * @return Estructura MovieFullDetails con la ficha completa.
     * @throws Error de red o parseo si falla la consulta a TMDB.
     */
    func fetchMovieFullDetails(tmdbId: Int) async throws -> MovieFullDetails {
        let json = try await fetchJSON(
            path: "/movie/\(tmdbId)",
            queryItems: [URLQueryItem(name: "language", value: "es-ES")]
        )
        let synopsis = json["overview"] as? String ?? ""
        let releaseDate = json["release_date"] as? String ?? ""
        let year = String(releaseDate.prefix(4))
        let runtime = json["runtime"] as? Int ?? 0
        let voteAvg = json["vote_average"] as? Double ?? 0.0
        let rating = voteAvg > 0 ? String(format: "%.1f", voteAvg) : ""
        let genresArr = (json["genres"] as? [[String: Any]]) ?? []
        let genres = genresArr.compactMap { $0["name"] as? String }.prefix(3).joined(separator: " • ")

        return MovieFullDetails(
            tmdbId: tmdbId,
            synopsis: synopsis,
            genres: genres,
            year: year,
            runtimeMinutes: runtime,
            rating: rating
        )
    }

    /**
     * Obtiene los detalles completos de una serie desde TMDB incluyendo sus temporadas válidas (season_number > 0).
     *
     * @param tmdbId Identificador numérico TMDB de la serie.
     * @return Estructura SeriesFullDetails con sinopsis, géneros, año y títulos de temporadas.
     * @throws Error de red o parseo si falla la consulta a TMDB.
     */
    func fetchSeriesFullDetails(tmdbId: Int) async throws -> SeriesFullDetails {
        let json = try await fetchJSON(
            path: "/tv/\(tmdbId)",
            queryItems: [URLQueryItem(name: "language", value: "es-ES")]
        )
        let synopsis = json["overview"] as? String ?? ""
        let firstAir = json["first_air_date"] as? String ?? ""
        let year = String(firstAir.prefix(4))
        let genresArr = (json["genres"] as? [[String: Any]]) ?? []
        let genres = genresArr.compactMap { $0["name"] as? String }.prefix(3).joined(separator: " • ")
        let seasonsArr = (json["seasons"] as? [[String: Any]]) ?? []
        let validSeasons = seasonsArr.filter { ($0["season_number"] as? Int ?? 0) > 0 }
        let titles = validSeasons.map { season in
            let num = season["season_number"] as? Int ?? 1
            return season["name"] as? String ?? "Temporada \(num)"
        }

        return SeriesFullDetails(
            synopsis: synopsis,
            genres: genres,
            year: year,
            seasonsCount: validSeasons.count,
            seasonTitles: titles
        )
    }

    /**
     * Descarga el listado de episodios de una temporada específica de una serie desde TMDB.
     *
     * @param tmdbId Identificador numérico TMDB de la serie.
     * @param seasonNumber Número de temporada a consultar.
     * @return Arreglo de Episode con título, duración, miniatura y sinopsis.
     * @throws Error de red o parseo si falla la consulta a TMDB.
     */
    func fetchSeasonEpisodes(tmdbId: Int, seasonNumber: Int) async throws -> [Episode] {
        let json = try await fetchJSON(
            path: "/tv/\(tmdbId)/season/\(seasonNumber)",
            queryItems: [URLQueryItem(name: "language", value: "es-ES")]
        )
        let arr = (json["episodes"] as? [[String: Any]]) ?? []
        return arr.map { ep in
            let epNum = ep["episode_number"] as? Int ?? 1
            let sNum = ep["season_number"] as? Int ?? seasonNumber
            let name = ep["name"] as? String ?? "Episodio \(epNum)"
            let overview = ep["overview"] as? String
            let runtime = ep["runtime"] as? Int ?? 0
            let stillPath = ep["still_path"] as? String
            let imageUrl = stillPath.map { "\(Constants.tmdbImageBaseURL)\($0)" }
            let durationStr = runtime > 0 ? "\(runtime) min" : nil

            return Episode(
                id: "\(tmdbId)_s\(sNum)_e\(epNum)",
                seriesId: "\(tmdbId)",
                seasonNumber: sNum,
                episodeNumber: epNum,
                title: name,
                duration: durationStr,
                imageUrl: imageUrl,
                synopsis: overview
            )
        }
    }

    /**
     * Consulta los proveedores de streaming/alquiler/compra donde está disponible un título en España (ES).
     *
     * @param tmdbId Identificador numérico TMDB del título.
     * @param isSeries Indica si se trata de una serie (true) o película (false).
     * @return Arreglo sin duplicados con los nombres comerciales de las plataformas disponibles en España.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func fetchWatchProviders(tmdbId: Int, isSeries: Bool) async throws -> [String] {
        let endpointType = isSeries ? "tv" : "movie"
        let json = try await fetchJSON(path: "/\(endpointType)/\(tmdbId)/watch/providers")
        guard let results = json["results"] as? [String: Any],
              let es = results["ES"] as? [String: Any] else {
            return []
        }

        var names: [String] = []
        for bucket in ["flatrate", "rent", "buy", "free", "ads"] {
            if let list = es[bucket] as? [[String: Any]] {
                for item in list {
                    if let providerName = item["provider_name"] as? String, !names.contains(providerName) {
                        names.append(providerName)
                    }
                }
            }
        }
        return names
    }

    /**
     * Obtiene el identificador externo de IMDb (formato "ttXXXXXXX") asociado a una película o serie de TMDB.
     *
     * @param tmdbId Identificador numérico TMDB del contenido.
     * @param isSeries Indica si el contenido es una serie (true) o una película (false).
     * @return Cadena con el IMDb ID si existe, o nil si TMDB no dispone de él.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func fetchImdbId(tmdbId: Int, isSeries: Bool) async throws -> String? {
        let endpointType = isSeries ? "tv" : "movie"
        let json = try await fetchJSON(path: "/\(endpointType)/\(tmdbId)/external_ids")
        let imdb = json["imdb_id"] as? String
        return (imdb?.isEmpty == false) ? imdb : nil
    }

    /**
     * Busca en TMDB la coincidencia exacta por título y tipo (película o serie) como respaldo para filas legadas sin ID numérico.
     *
     * @param title Título del contenido a localizar.
     * @param isSeries Indica si debe buscarse en series (/search/tv) o películas (/search/movie).
     * @return MediaItem resuelto desde TMDB, o nil si no se encuentra coincidencia.
     */
    func resolveItemByTitle(title: String, isSeries: Bool) async -> MediaItem? {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty else { return nil }
        let endpoint = isSeries ? "/search/tv" : "/search/movie"
        guard let json = try? await fetchJSON(
            path: endpoint,
            queryItems: [
                URLQueryItem(name: "query", value: cleanTitle),
                URLQueryItem(name: "language", value: "es-ES"),
                URLQueryItem(name: "page", value: "1")
            ]
        ) else {
            return nil
        }
        let candidates = parseMediaList(json, forcedType: isSeries ? "serie" : "movie")
        if let exact = candidates.first(where: { $0.title.caseInsensitiveCompare(cleanTitle) == .orderedSame }) {
            return exact
        }
        return candidates.first
    }

    // MARK: - Parseo
    /**
     * Transforma el arreglo "results" de una respuesta JSON de TMDB en una lista de MediaItem válidos.
     *
     * @param json Diccionario JSON devuelto por TMDB.
     * @param forcedType Tipo forzado opcional ("movie" o "serie") cuando el endpoint no incluye media_type.
     * @return Arreglo de MediaItem parseados correctamente.
     */
    private func parseMediaList(_ json: [String: Any], forcedType: String? = nil) -> [MediaItem] {
        guard let results = json["results"] as? [[String: Any]] else { return [] }
        return results.compactMap { parseSingleItem($0, forcedType: forcedType) }
    }

    /**
     * Convierte un diccionario JSON individual de TMDB en un MediaItem, descartando personas y elementos sin póster.
     *
     * @param dict Diccionario JSON correspondiente a una película o serie.
     * @param forcedType Tipo de medio forzado opcional ("movie" o "serie").
     * @return Instancia MediaItem construida, o nil si el elemento no cumple los requisitos mínimos.
     */
    private func parseSingleItem(_ dict: [String: Any], forcedType: String? = nil) -> MediaItem? {
        if let mediaType = dict["media_type"] as? String, mediaType == "person" {
            return nil
        }
        guard let posterPath = dict["poster_path"] as? String, !posterPath.isEmpty else {
            return nil
        }
        guard let rawId = dict["id"] as? Int else { return nil }

        let rawType = forcedType ?? (dict["media_type"] as? String == "tv" ? "serie" : "movie")
        let title = (dict["title"] as? String) ?? (dict["name"] as? String) ?? "Sin título"
        let backdropPath = dict["backdrop_path"] as? String
        let dateStr = (dict["release_date"] as? String) ?? (dict["first_air_date"] as? String) ?? ""
        let year = String(dateStr.prefix(4))
        let voteAvg = dict["vote_average"] as? Double ?? 0.0
        let rating = voteAvg > 0 ? String(format: "%.1f", voteAvg) : nil
        let overview = dict["overview"] as? String

        let genreIds = (dict["genre_ids"] as? [Int]) ?? []
        let genreNames = genreIds.compactMap { Self.genreMap[$0] }.prefix(3).joined(separator: " • ")

        return MediaItem(
            id: "\(rawId)",
            title: title,
            type: rawType,
            posterUrl: "\(Constants.tmdbImageBaseURL)\(posterPath)",
            backdropUrl: backdropPath.map { "\(Constants.tmdbBackdropBaseURL)\($0)" },
            year: year.isEmpty ? nil : year,
            rating: rating,
            info: genreNames.isEmpty ? nil : genreNames,
            synopsis: overview,
            link: "\(rawId)"
        )
    }
}
