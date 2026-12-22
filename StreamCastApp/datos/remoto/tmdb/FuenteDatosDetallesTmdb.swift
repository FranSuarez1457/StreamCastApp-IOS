import Foundation

/// Fuente remota TMDB dedicada a fichas completas, episodios, proveedores en España, IMDb IDs, recomendaciones y similares.
final class FuenteDatosDetallesTmdb {
    private let http: EjecutorHttpTmdb

    /**
     * Inicializa la fuente de detalles TMDB con el ejecutor HTTP base.
     *
     * @param http Ejecutor HTTP EjecutorHttpTmdb.
     */
    init(http: EjecutorHttpTmdb) {
        self.http = http
    }

    /**
     * Obtiene los detalles completos de una película desde TMDB (sinopsis, géneros, año, duración y nota media).
     *
     * @param idTmdb Identificador numérico TMDB de la película.
     * @return Estructura DetallesPelicula con la ficha completa.
     * @throws Error de red o parseo si falla la consulta a TMDB.
     */
    func obtenerDetallesPelicula(idTmdb: Int) async throws -> DetallesPelicula {
        let json = try await http.obtenerJSON(
            ruta: "/movie/\(idTmdb)",
            parametros: [URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual())]
        )
        let titulo = (json["title"] as? String) ?? (json["original_title"] as? String) ?? ""
        let sinopsis = json["overview"] as? String ?? ""
        let fechaEstreno = json["release_date"] as? String ?? ""
        let anio = String(fechaEstreno.prefix(4))
        let duracion = json["runtime"] as? Int ?? 0
        let notaMedia = json["vote_average"] as? Double ?? 0.0
        let valoracion = notaMedia > 0 ? MapeadorJsonTmdb.formatearValoracionLocal(notaMedia) : ""
        let listaGeneros = (json["genres"] as? [[String: Any]]) ?? []
        let generos = listaGeneros.compactMap { $0["name"] as? String }.prefix(3).joined(separator: " • ")

        return DetallesPelicula(
            idTmdb: idTmdb,
            titulo: titulo,
            sinopsis: sinopsis,
            generos: generos,
            anio: anio,
            duracionMinutos: duracion,
            valoracion: valoracion
        )
    }

    /**
     * Obtiene los detalles completos de una serie desde TMDB incluyendo sus temporadas válidas (season_number > 0).
     *
     * @param idTmdb Identificador numérico TMDB de la serie.
     * @return Estructura DetallesSerie con sinopsis, géneros, año y títulos de temporadas.
     * @throws Error de red o parseo si falla la consulta a TMDB.
     */
    func obtenerDetallesSerie(idTmdb: Int) async throws -> DetallesSerie {
        let json = try await http.obtenerJSON(
            ruta: "/tv/\(idTmdb)",
            parametros: [URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual())]
        )
        let titulo = (json["name"] as? String) ?? (json["original_name"] as? String) ?? ""
        let sinopsis = json["overview"] as? String ?? ""
        let primeraEmision = json["first_air_date"] as? String ?? ""
        let anio = String(primeraEmision.prefix(4))
        let listaGeneros = (json["genres"] as? [[String: Any]]) ?? []
        let generos = listaGeneros.compactMap { $0["name"] as? String }.prefix(3).joined(separator: " • ")
        let listaTemporadas = (json["seasons"] as? [[String: Any]]) ?? []
        let temporadasValidas = listaTemporadas.filter { ($0["season_number"] as? Int ?? 0) > 0 }
        let titulos = temporadasValidas.map { temporada in
            let numero = temporada["season_number"] as? Int ?? 1
            return temporada["name"] as? String ?? "Temporada \(numero)"
        }

        return DetallesSerie(
            titulo: titulo,
            sinopsis: sinopsis,
            generos: generos,
            anio: anio,
            cantidadTemporadas: temporadasValidas.count,
            titulosTemporadas: titulos
        )
    }

    /**
     * Descarga el listado de episodios de una temporada específica de una serie desde TMDB.
     *
     * @param idTmdb Identificador numérico TMDB de la serie.
     * @param numeroTemporada Número de temporada a consultar.
     * @return Arreglo de Episodio con título, duración, miniatura y sinopsis.
     * @throws Error de red o parseo si falla la consulta a TMDB.
     */
    func obtenerEpisodiosTemporada(idTmdb: Int, numeroTemporada: Int) async throws -> [Episodio] {
        let json = try await http.obtenerJSON(
            ruta: "/tv/\(idTmdb)/season/\(numeroTemporada)",
            parametros: [URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual())]
        )
        let arreglo = (json["episodes"] as? [[String: Any]]) ?? []
        return arreglo.map { ep in
            let numEpisodio = ep["episode_number"] as? Int ?? 1
            let numTemporada = ep["season_number"] as? Int ?? numeroTemporada
            let nombre = ep["name"] as? String ?? "Episodio \(numEpisodio)"
            let sinopsis = ep["overview"] as? String
            let duracion = ep["runtime"] as? Int ?? 0
            let rutaImagen = ep["still_path"] as? String
            let urlImagen = rutaImagen.map { "\(Constantes.urlBaseImagenTmdb)\($0)" }
            let textoDuracion = duracion > 0 ? "\(duracion) min" : nil

            return Episodio(
                id: "\(idTmdb)_s\(numTemporada)_e\(numEpisodio)",
                idSerie: "\(idTmdb)",
                numeroTemporada: numTemporada,
                numeroEpisodio: numEpisodio,
                titulo: nombre,
                duracion: textoDuracion,
                urlImagen: urlImagen,
                sinopsis: sinopsis
            )
        }
    }

    /**
     * Consulta los proveedores de streaming/alquiler/compra donde está disponible un título en España (ES).
     *
     * @param idTmdb Identificador numérico TMDB del título.
     * @param esSerie Indica si se trata de una serie (true) o película (false).
     * @return Arreglo sin duplicados con los nombres comerciales de las plataformas en España.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func obtenerProveedoresVisualizacion(idTmdb: Int, esSerie: Bool) async throws -> [String] {
        let tipoEndpoint = esSerie ? "tv" : "movie"
        let json = try await http.obtenerJSON(ruta: "/\(tipoEndpoint)/\(idTmdb)/watch/providers")
        guard let resultados = json["results"] as? [String: Any],
              let espana = resultados["ES"] as? [String: Any] else {
            return []
        }

        var nombres: [String] = []
        for categoria in ["flatrate", "rent", "buy", "free", "ads"] {
            if let lista = espana[categoria] as? [[String: Any]] {
                for elemento in lista {
                    if let nombreProveedor = elemento["provider_name"] as? String, !nombres.contains(nombreProveedor) {
                        nombres.append(nombreProveedor)
                    }
                }
            }
        }
        return nombres
    }

    /**
     * Obtiene el identificador externo de IMDb (formato "ttXXXXXXX") asociado a una película o serie de TMDB.
     *
     * @param idTmdb Identificador numérico TMDB del contenido.
     * @param esSerie Indica si el contenido es una serie (true) o película (false).
     * @return Cadena con el IMDb ID si existe, o nil si TMDB no dispone de él.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func obtenerIdImdb(idTmdb: Int, esSerie: Bool) async throws -> String? {
        let tipoEndpoint = esSerie ? "tv" : "movie"
        let json = try await http.obtenerJSON(ruta: "/\(tipoEndpoint)/\(idTmdb)/external_ids")
        let imdb = json["imdb_id"] as? String
        return (imdb?.isEmpty == false) ? imdb : nil
    }

    /**
     * Obtiene recomendaciones personalizadas en TMDB a partir de una película o serie concreta.
     *
     * @param idTmdb Identificador numérico TMDB del título de referencia.
     * @param esSerie Indica si la referencia es una serie (true) o una película (false).
     * @return Arreglo de ElementoMedia recomendados.
     * @throws Error de red o parseo si falla la consulta a TMDB.
     */
    func obtenerRecomendaciones(idTmdb: Int, esSerie: Bool) async throws -> [ElementoMedia] {
        let tipoEndpoint = esSerie ? "tv" : "movie"
        let json = try await http.obtenerJSON(
            ruta: "/\(tipoEndpoint)/\(idTmdb)/recommendations",
            parametros: [URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual())]
        )
        return MapeadorJsonTmdb.parsearListaMultimedia(json, tipoForzado: esSerie ? "serie" : "movie")
    }

    /**
     * Obtiene títulos similares en TMDB para una película o serie determinada.
     *
     * @param idTmdb Identificador numérico TMDB del título base.
     * @param esSerie Indica si el contenido base es una serie (true) o película (false).
     * @return Arreglo de ElementoMedia similares.
     * @throws Error de red o parseo si falla la consulta a TMDB.
     */
    func obtenerSimilares(idTmdb: Int, esSerie: Bool) async throws -> [ElementoMedia] {
        let tipoEndpoint = esSerie ? "tv" : "movie"
        let json = try await http.obtenerJSON(
            ruta: "/\(tipoEndpoint)/\(idTmdb)/similar",
            parametros: [URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual())]
        )
        return MapeadorJsonTmdb.parsearListaMultimedia(json, tipoForzado: esSerie ? "serie" : "movie")
    }

    /**
     * Obtiene las temporadas válidas (`season_number > 0`, `episode_count > 0`) ordenadas ascendentemente
     * y la valoración media de la serie desde TMDB.
     */
    func obtenerEstadoTemporadasSerie(idTmdb: Int) async -> (temporadas: [(numero: Int, totalEpisodios: Int)], valoracion: String)? {
        guard let json = try? await http.obtenerJSON(
            ruta: "/tv/\(idTmdb)",
            parametros: [URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual())]
        ) else { return nil }
        let notaMedia = json["vote_average"] as? Double ?? 0.0
        let valoracion = notaMedia > 0 ? MapeadorJsonTmdb.formatearValoracionLocal(notaMedia) : "0.0"
        let temporadasCrudas = (json["seasons"] as? [[String: Any]]) ?? []
        var validas: [(numero: Int, totalEpisodios: Int)] = []
        for temp in temporadasCrudas {
            let num = temp["season_number"] as? Int ?? 0
            let count = temp["episode_count"] as? Int ?? 0
            if num > 0 && count > 0 {
                validas.append((numero: num, totalEpisodios: count))
            }
        }
        validas.sort { $0.numero < $1.numero }
        guard !validas.isEmpty else { return nil }
        return (validas, valoracion)
    }

    /**
     * Calcula el siguiente episodio real de una serie a partir de las temporadas válidas de TMDB.
     */
    static func calcularSiguienteEpisodio(
        temporadas: [(numero: Int, totalEpisodios: Int)],
        temporadaActual: Int,
        episodioActual: Int
    ) -> (temporada: Int, episodio: Int)? {
        let validas = temporadas
            .filter { $0.numero > 0 && $0.totalEpisodios > 0 }
            .sorted { $0.numero < $1.numero }
        guard !validas.isEmpty else { return nil }
        if let actual = validas.first(where: { $0.numero == temporadaActual }),
           episodioActual < actual.totalEpisodios {
            return (temporadaActual, episodioActual + 1)
        }
        if let siguienteTemp = validas.first(where: { $0.numero > temporadaActual }) {
            return (siguienteTemp.numero, 1)
        }
        return nil
    }
}
