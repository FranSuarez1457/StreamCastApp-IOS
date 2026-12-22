import Foundation

/// Alias de compatibilidad hacia RepositorioStreams.
typealias ResolutorStreams = RepositorioStreams

/// Repositorio orquestador de fuentes de vídeo que combina streams propios en Supabase, addons Stremio, Real-Debrid y puntuación.
final class RepositorioStreams {
    static let compartido = RepositorioStreams()

    private let sesion: URLSession = {
        let configuracion = URLSessionConfiguration.default
        configuracion.timeoutIntervalForRequest = 8
        configuracion.timeoutIntervalForResource = 10
        return URLSession(configuration: configuracion)
    }()

    private lazy var fuenteRemota = FuenteDatosStreamsRemotos(sesion: sesion)
    private lazy var resolutorRd = ResolutorRealDebrid(sesion: sesion)

    /**
     * Inicializador disponible para inyección de dependencias y singleton compartido.
     */
    init() {}

    /**
     * Devuelve streams públicos de demostración como respaldo cuando no hay fuentes.
     *
     * @return Arreglo de OpcionStream de prueba.
     */
    func obtenerStreamsDemo() -> [OpcionStream] {
        fuenteRemota.obtenerStreamsDemo()
    }

    /**
     * Consulta exclusivamente los streams personalizados registrados en la tabla custom_streams de Supabase.
     *
     * @param idImdb Identificador IMDb opcional.
     * @param idTmdb Identificador TMDB opcional.
     * @param esSerie Indica si es serie o película.
     * @param temporada Número de temporada (para series).
     * @param episodio Número de episodio (para series).
     * @return Arreglo de OpcionStream privados activos.
     */
    func obtenerStreamsPersonalizados(
        idImdb: String?,
        idTmdb: Int?,
        esSerie: Bool,
        temporada: Int = 1,
        episodio: Int = 1
    ) async -> [OpcionStream] {
        guard let registros = try? await ClienteSupabase.compartido.obtenerStreamsPropios(
            idImdb: idImdb,
            idTmdb: idTmdb,
            tipoMedio: esSerie ? "serie" : "movie",
            temporada: esSerie ? temporada : nil,
            episodio: esSerie ? episodio : nil
        ) else {
            return []
        }
        return MapeadorJsonSupabase.mapearStreamsPropios(registros)
    }

    /**
     * Busca todas las fuentes reproducibles (servidores propios + complementos Stremio en paralelo) y las ordena por puntuación.
     *
     * @param idImdb Identificador IMDb ("tt...") requerido por addons Stremio.
     * @param idTmdb Identificador numérico TMDB opcional.
     * @param esSerie Indica si el contenido es serie o película.
     * @param temporada Número de temporada en caso de serie.
     * @param episodio Número de episodio en caso de serie.
     * @param claveRealDebrid Token personal opcional de Real-Debrid.
     * @return Arreglo de OpcionStream ordenado descendentemente por prioridad.
     */
    func obtenerFuentes(
        idImdb: String?,
        idTmdb: Int?,
        esSerie: Bool,
        temporada: Int = 1,
        episodio: Int = 1,
        claveRealDebrid: String?
    ) async -> [OpcionStream] {
        var recopilados = await obtenerStreamsPersonalizados(
            idImdb: idImdb,
            idTmdb: idTmdb,
            esSerie: esSerie,
            temporada: temporada,
            episodio: episodio
        )

        guard let idImdb, idImdb.hasPrefix("tt") else {
            return recopilados.isEmpty ? fuenteRemota.obtenerStreamsDemo() : recopilados
        }

        let consultas = ConstructorConsultasComplementos.construir(
            idImdb: idImdb,
            esSerie: esSerie,
            temporada: temporada,
            episodio: episodio,
            claveRealDebrid: claveRealDebrid
        )
        let resultadosAddons = await fuenteRemota.consultarComplementosEnParalelo(consultas)
        recopilados.append(contentsOf: resultadosAddons)

        if recopilados.isEmpty { return fuenteRemota.obtenerStreamsDemo() }
        return OrdenadorStreams.ordenar(recopilados)
    }

    /**
     * Resuelve un enlace magnet/hashInfo mediante ResolutorRealDebrid hasta obtener una URL HTTPS directa.
     *
     * @param hashInfo Hash BTIH del torrent.
     * @param claveApi Token Bearer personal de Real-Debrid.
     * @return URL directa reproducible o descargable.
     * @throws NSError si falla algún paso de Real-Debrid.
     */
    func resolverTorrentViaRealDebrid(hashInfo: String, claveApi: String) async throws -> String {
        try await resolutorRd.resolverTorrent(hashInfo: hashInfo, claveApi: claveApi)
    }
}
