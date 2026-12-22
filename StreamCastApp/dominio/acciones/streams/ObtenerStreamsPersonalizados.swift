import Foundation

/// Caso de uso para consultar únicamente los streams privados de Supabase (reproducción directa sin selector).
final class ObtenerStreamsPersonalizados {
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
     * Obtiene los enlaces privados activos registrados en custom_streams para el título indicado.
     *
     * @param idImdb Identificador IMDb opcional.
     * @param idTmdb Identificador TMDB opcional.
     * @param esSerie Indica si es serie o película.
     * @param temporada Número de temporada (para series).
     * @param episodio Número de episodio (para series).
     * @return Arreglo de OpcionStream propios disponibles.
     */
    func ejecutar(
        idImdb: String?,
        idTmdb: Int?,
        esSerie: Bool,
        temporada: Int = 1,
        episodio: Int = 1
    ) async -> [OpcionStream] {
        await repositorio.obtenerStreamsPersonalizados(
            idImdb: idImdb,
            idTmdb: idTmdb,
            esSerie: esSerie,
            temporada: temporada,
            episodio: episodio
        )
    }
}
