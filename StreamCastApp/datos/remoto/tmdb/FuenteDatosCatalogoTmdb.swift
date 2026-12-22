import Foundation

/// Fuente remota TMDB dedicada a tendencias, populares, catálogos filtrados, plataformas y colecciones editoriales.
final class FuenteDatosCatalogoTmdb {
    private let http: EjecutorHttpTmdb

    /**
     * Inicializa la fuente de catálogos TMDB con el ejecutor HTTP base.
     *
     * @param http Ejecutor HTTP EjecutorHttpTmdb.
     */
    init(http: EjecutorHttpTmdb) {
        self.http = http
    }

    /**
     * Obtiene las tendencias semanales globales (películas y series) en español.
     *
     * @return Arreglo de ElementoMedia en tendencia.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func obtenerTendencias() async throws -> [ElementoMedia] {
        let json = try await http.obtenerJSON(
            ruta: "/trending/all/week",
            parametros: [URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual())]
        )
        return MapeadorJsonTmdb.parsearListaMultimedia(json)
    }

    /**
     * Obtiene una página del catálogo de películas populares en español desde TMDB.
     *
     * @param pagina Número de página a solicitar (por defecto 1).
     * @return Arreglo de ElementoMedia de tipo película.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func obtenerPeliculasPopulares(pagina: Int = 1) async throws -> [ElementoMedia] {
        let json = try await http.obtenerJSON(
            ruta: "/movie/popular",
            parametros: [
                URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual()),
                URLQueryItem(name: "page", value: "\(pagina)")
            ]
        )
        return MapeadorJsonTmdb.parsearListaMultimedia(json, tipoForzado: "movie")
    }

    /**
     * Obtiene una página del catálogo de series populares en español desde TMDB.
     *
     * @param pagina Número de página a solicitar (por defecto 1).
     * @return Arreglo de ElementoMedia de tipo serie.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func obtenerSeriesPopulares(pagina: Int = 1) async throws -> [ElementoMedia] {
        let json = try await http.obtenerJSON(
            ruta: "/tv/popular",
            parametros: [
                URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual()),
                URLQueryItem(name: "page", value: "\(pagina)")
            ]
        )
        return MapeadorJsonTmdb.parsearListaMultimedia(json, tipoForzado: "serie")
    }

    /**
     * Obtiene una página de las películas mejor valoradas ("Joyas Aclamadas") en español desde TMDB.
     *
     * @param pagina Número de página a solicitar (por defecto 1).
     * @return Arreglo de ElementoMedia ordenados por valoración.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func obtenerPeliculasMejorValoradas(pagina: Int = 1) async throws -> [ElementoMedia] {
        let json = try await http.obtenerJSON(
            ruta: "/movie/top_rated",
            parametros: [
                URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual()),
                URLQueryItem(name: "page", value: "\(pagina)")
            ]
        )
        return MapeadorJsonTmdb.parsearListaMultimedia(json, tipoForzado: "movie")
    }

    /**
     * Consulta /discover de TMDB aplicando filtros combinables de ordenación, género, plataforma ES y festividad.
     *
     * @param tipo Tipo de catálogo ("movie" o "tv").
     * @param pagina Número de página a consultar.
     * @param orden Criterio de ordenación.
     * @param nombreGenero Nombre del género en español o "Todos los géneros".
     * @param nombrePlataforma Nombre de la plataforma OTT o "Todas".
     * @param nombreFestividad Temática festiva o "Todas".
     * @return Arreglo de ElementoMedia filtrados según los parámetros indicados.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func obtenerCatalogoGeneral(
        tipo: String,
        pagina: Int,
        orden: String,
        nombreGenero: String,
        nombrePlataforma: String,
        nombreFestividad: String
    ) async throws -> [ElementoMedia] {
        let tipoEndpoint = tipo == "movie" ? "movie" : "tv"
        var parametros: [URLQueryItem] = [
            URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual()),
            URLQueryItem(name: "page", value: "\(pagina)")
        ]

        let ordenarPor: String
        switch orden {
        case "Mejor valoradas":
            ordenarPor = "vote_average.desc"
            parametros.append(URLQueryItem(name: "vote_count.gte", value: "200"))
        case "Más recientes":
            ordenarPor = tipoEndpoint == "movie" ? "primary_release_date.desc" : "first_air_date.desc"
            parametros.append(URLQueryItem(name: "vote_count.gte", value: "20"))
        case "A - Z":
            ordenarPor = tipoEndpoint == "movie" ? "title.asc" : "name.asc"
        default:
            ordenarPor = "popularity.desc"
        }
        parametros.append(URLQueryItem(name: "sort_by", value: ordenarPor))

        if nombreGenero != "Todos los géneros" {
            let idGenero = tipoEndpoint == "movie"
                ? MapeadorJsonTmdb.idGeneroPelicula(para: nombreGenero)
                : MapeadorJsonTmdb.idGeneroSerie(para: nombreGenero)
            if let idGenero { parametros.append(URLQueryItem(name: "with_genres", value: idGenero)) }
        }

        if let idPlataforma = MapeadorJsonTmdb.idPlataforma(para: nombrePlataforma) {
            parametros.append(URLQueryItem(name: "watch_region", value: "ES"))
            parametros.append(URLQueryItem(name: "with_watch_providers", value: idPlataforma))
        }

        switch nombreFestividad {
        case "Navidad": parametros.append(URLQueryItem(name: "with_keywords", value: "207317|65"))
        case "Halloween": parametros.append(URLQueryItem(name: "with_keywords", value: "3335"))
        case "San Valentín": parametros.append(URLQueryItem(name: "with_genres", value: "10749"))
        case "Verano": parametros.append(URLQueryItem(name: "with_keywords", value: "9799|10292"))
        default: break
        }

        let json = try await http.obtenerJSON(ruta: "/discover/\(tipoEndpoint)", parametros: parametros)
        return MapeadorJsonTmdb.parsearListaMultimedia(json, tipoForzado: tipoEndpoint == "movie" ? "movie" : "serie")
    }

    /**
     * Obtiene el catálogo filtrado por una plataforma de streaming concreta en España (región ES).
     *
     * @param idProveedor Identificador numérico TMDB del proveedor de streaming.
     * @param filtroTipo Filtro de tipo ("Todo", "Películas" o "Series").
     * @param nombreGenero Nombre del género en español o "Todos los géneros".
     * @param pagina Número de página a solicitar.
     * @return Arreglo combinado de ElementoMedia disponibles en la plataforma seleccionada.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func obtenerCatalogoFiltrado(idProveedor: Int, filtroTipo: String, nombreGenero: String, pagina: Int) async throws -> [ElementoMedia] {
        var resultados: [ElementoMedia] = []

        if filtroTipo == "Todo" || filtroTipo == "Películas" {
            var parametros = [
                URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual()),
                URLQueryItem(name: "watch_region", value: "ES"),
                URLQueryItem(name: "with_watch_providers", value: "\(idProveedor)"),
                URLQueryItem(name: "sort_by", value: "popularity.desc"),
                URLQueryItem(name: "page", value: "\(pagina)")
            ]
            if let idGenero = MapeadorJsonTmdb.idGeneroPelicula(para: nombreGenero) {
                parametros.append(URLQueryItem(name: "with_genres", value: idGenero))
            }
            let json = try await http.obtenerJSON(ruta: "/discover/movie", parametros: parametros)
            resultados.append(contentsOf: MapeadorJsonTmdb.parsearListaMultimedia(json, tipoForzado: "movie"))
        }

        if filtroTipo == "Todo" || filtroTipo == "Series" {
            var parametros = [
                URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual()),
                URLQueryItem(name: "watch_region", value: "ES"),
                URLQueryItem(name: "with_watch_providers", value: "\(idProveedor)"),
                URLQueryItem(name: "sort_by", value: "popularity.desc"),
                URLQueryItem(name: "page", value: "\(pagina)")
            ]
            if let idGenero = MapeadorJsonTmdb.idGeneroSerie(para: nombreGenero) {
                parametros.append(URLQueryItem(name: "with_genres", value: idGenero))
            }
            let json = try await http.obtenerJSON(ruta: "/discover/tv", parametros: parametros)
            resultados.append(contentsOf: MapeadorJsonTmdb.parsearListaMultimedia(json, tipoForzado: "serie"))
        }

        if filtroTipo == "Todo" { resultados.shuffle() }
        return resultados
    }

    /**
     * Agrega y deduplica los títulos pertenecientes a una colección editorial (colecciones TMDB, IDs manuales y discover).
     *
     * @param coleccion Definición ColeccionExplorar con sus criterios de búsqueda.
     * @param pagina Número de página para las consultas /discover (en página 1 se incluyen los títulos curados).
     * @return Arreglo único de ElementoMedia pertenecientes a la colección.
     * @throws Error de red si ocurre un fallo no controlado.
     */
    func obtenerColeccionExplorar(coleccion: ColeccionExplorar, pagina: Int = 1) async throws -> [ElementoMedia] {
        var recopilados: [ElementoMedia] = []

        if pagina == 1 {
            for idColeccion in coleccion.idsColeccion {
                if let json = try? await http.obtenerJSON(ruta: "/collection/\(idColeccion)", parametros: [URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual())]),
                   let partes = json["parts"] as? [[String: Any]] {
                    recopilados.append(contentsOf: partes.compactMap { MapeadorJsonTmdb.parsearElementoUnico($0, tipoForzado: "movie") })
                }
            }
            for idPelicula in coleccion.idsPeliculasManuales {
                if let json = try? await http.obtenerJSON(ruta: "/movie/\(idPelicula)", parametros: [URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual())]),
                   let elemento = MapeadorJsonTmdb.parsearElementoUnico(json, tipoForzado: "movie") {
                    recopilados.append(elemento)
                }
            }
            for idSerie in coleccion.idsSeriesManuales {
                if let json = try? await http.obtenerJSON(ruta: "/tv/\(idSerie)", parametros: [URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual())]),
                   let elemento = MapeadorJsonTmdb.parsearElementoUnico(json, tipoForzado: "serie") {
                    recopilados.append(elemento)
                }
            }
        }

        let requiereDescubrir = !coleccion.idsEstudio.isEmpty || !coleccion.idsGeneros.isEmpty || !coleccion.idsPalabrasClave.isEmpty
        if requiereDescubrir {
            var parametros: [URLQueryItem] = [
                URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual()),
                URLQueryItem(name: "sort_by", value: "popularity.desc"),
                URLQueryItem(name: "page", value: "\(pagina)")
            ]
            if !coleccion.idsEstudio.isEmpty {
                parametros.append(URLQueryItem(name: "with_companies", value: coleccion.idsEstudio.map(String.init).joined(separator: "|")))
            }
            if !coleccion.idsGeneros.isEmpty { parametros.append(URLQueryItem(name: "with_genres", value: coleccion.idsGeneros)) }
            if !coleccion.idsPalabrasClave.isEmpty { parametros.append(URLQueryItem(name: "with_keywords", value: coleccion.idsPalabrasClave)) }
            if !coleccion.sinGeneros.isEmpty { parametros.append(URLQueryItem(name: "without_genres", value: coleccion.sinGeneros)) }

            if let jsonPeliculas = try? await http.obtenerJSON(ruta: "/discover/movie", parametros: parametros) {
                recopilados.append(contentsOf: MapeadorJsonTmdb.parsearListaMultimedia(jsonPeliculas, tipoForzado: "movie"))
            }
            if coleccion.idsEstudio.isEmpty, let jsonSeries = try? await http.obtenerJSON(ruta: "/discover/tv", parametros: parametros) {
                recopilados.append(contentsOf: MapeadorJsonTmdb.parsearListaMultimedia(jsonSeries, tipoForzado: "serie"))
            }
        }

        var vistos = Set<String>()
        return recopilados.filter { vistos.insert($0.claveIdentidadUnica).inserted }
    }
}
