import Foundation

/// Caso de uso para recopilar y puntuar todas las fuentes reproducibles (propias y addons Stremio).
final class ObtenerStreams {
    private let repositorio: RepositorioStreams

    /**
     * Inicializa el caso de uso con el repositorio de streams.
     *
     * @param repositorio Instancia RepositorioStreams.
     */
    init(repositorio: RepositorioStreams) {
        self.repositorio = repositorio
    }

    /**
     * Busca fuentes disponibles para una película o episodio y las ordena por puntuación.
     *
     * @param idImdb Identificador IMDb opcional.
     * @param idTmdb Identificador TMDB opcional.
     * @param esSerie Indica si es serie o película.
     * @param temporada Número de temporada.
     * @param episodio Número de episodio.
     * @param claveRealDebrid Token opcional de Real-Debrid.
     * @return Arreglo ordenado de OpcionStream.
     */
    func ejecutar(
        idImdb: String?,
        idTmdb: Int?,
        esSerie: Bool,
        temporada: Int = 1,
        episodio: Int = 1,
        claveRealDebrid: String?
    ) async -> [OpcionStream] {
        await repositorio.obtenerFuentes(
            idImdb: idImdb,
            idTmdb: idTmdb,
            esSerie: esSerie,
            temporada: temporada,
            episodio: episodio,
            claveRealDebrid: claveRealDebrid
        )
    }
}
