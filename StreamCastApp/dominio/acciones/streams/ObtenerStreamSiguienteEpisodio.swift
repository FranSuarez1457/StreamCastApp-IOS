import Foundation

/// Caso de uso que localiza el siguiente episodio de una serie y resuelve un stream reproducible para reproducción automática.
final class ObtenerStreamSiguienteEpisodio {
    private let repositorioCatalogo: RepositorioCatalogo
    private let repositorioStreams: RepositorioStreams

    /**
     * Inicializa el caso de uso con los repositorios de catálogo y streams.
     *
     * @param repositorioCatalogo Instancia RepositorioCatalogo.
     * @param repositorioStreams Instancia RepositorioStreams.
     */
    init(repositorioCatalogo: RepositorioCatalogo, repositorioStreams: RepositorioStreams) {
        self.repositorioCatalogo = repositorioCatalogo
        self.repositorioStreams = repositorioStreams
    }

    /**
     * Busca el capítulo siguiente (misma temporada o episodio 1 de la temporada siguiente) y prepara su DatosReproduccion.
     *
     * @param actual Paquete DatosReproduccion del episodio actualmente en reproducción.
     * @param claveRealDebrid Token opcional de Real-Debrid para resolver enlaces magnet.
     * @return Tupla con el Episodio siguiente y su DatosReproduccion listo para lanzar, o nil si no existe siguiente.
     */
    func ejecutar(desde actual: DatosReproduccion, claveRealDebrid: String?) async -> (episodio: Episodio, datos: DatosReproduccion)? {
        guard actual.tipoMedio == "serie",
              let idTmdb = actual.idTmdbSerie,
              let temporadaActual = actual.numeroTemporada,
              let episodioActual = actual.numeroEpisodio else {
            return nil
        }

        let nombreSerie = actual.tituloSerie ?? actual.titulo
        var episodioSiguiente: Episodio? = nil

        if let episodiosTemp = try? await repositorioCatalogo.obtenerEpisodiosTemporada(idTmdb: idTmdb, numeroTemporada: temporadaActual) {
            episodioSiguiente = episodiosTemp.first(where: { $0.numeroEpisodio == episodioActual + 1 })
        }
        if episodioSiguiente == nil,
           let episodiosSigTemp = try? await repositorioCatalogo.obtenerEpisodiosTemporada(idTmdb: idTmdb, numeroTemporada: temporadaActual + 1) {
            episodioSiguiente = episodiosSigTemp.first(where: { $0.numeroEpisodio == 1 }) ?? episodiosSigTemp.first
        }

        guard let siguiente = episodioSiguiente else { return nil }

        var idImdb = actual.idImdbSerie
        if idImdb == nil {
            idImdb = try? await repositorioCatalogo.obtenerIdImdb(idTmdb: idTmdb, esSerie: true)
        }

        let fuentes = await repositorioStreams.obtenerFuentes(
            idImdb: idImdb,
            idTmdb: idTmdb,
            esSerie: true,
            temporada: siguiente.numeroTemporada,
            episodio: siguiente.numeroEpisodio,
            claveRealDebrid: claveRealDebrid
        )
        guard !fuentes.isEmpty else { return nil }

        var urlPrincipal: String? = nil
        for fuente in fuentes {
            if fuente.urlVideo.hasPrefix("http") {
                urlPrincipal = fuente.urlVideo
                break
            } else if fuente.urlVideo.hasPrefix("magnet:"), !fuente.hashInfo.isEmpty,
                      let claveRealDebrid, !claveRealDebrid.isEmpty {
                if let resuelta = try? await repositorioStreams.resolverTorrentViaRealDebrid(hashInfo: fuente.hashInfo, claveApi: claveRealDebrid) {
                    urlPrincipal = resuelta
                    break
                }
            }
        }
        guard let urlFinal = urlPrincipal else { return nil }

        let alternativas = fuentes
            .filter { $0.urlVideo.hasPrefix("http") && $0.urlVideo != urlFinal }
            .prefix(4)
            .map(\.urlVideo)

        let datosPreparados = DatosReproduccion(
            urlVideo: urlFinal,
            titulo: "\(nombreSerie) - T\(siguiente.numeroTemporada)E\(siguiente.numeroEpisodio)",
            urlsAlternativas: Array(alternativas),
            urlPoster: actual.urlPoster,
            idMedio: "\(idTmdb)",
            tipoMedio: "serie",
            posicionInicialMs: 0,
            idImdbSerie: idImdb,
            idTmdbSerie: idTmdb,
            numeroTemporada: siguiente.numeroTemporada,
            numeroEpisodio: siguiente.numeroEpisodio,
            tituloSerie: nombreSerie
        )
        return (siguiente, datosPreparados)
    }
}
