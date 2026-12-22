import Foundation

/// Caso de uso para obtener los episodios de una temporada concreta de una serie.
final class ObtenerEpisodiosTemporada {
    private let repositorio: RepositorioCatalogo

    /**
     * Inicializa el caso de uso con el repositorio de catálogo.
     *
     * @param repositorio Instancia RepositorioCatalogo.
     */
    init(repositorio: RepositorioCatalogo) {
        self.repositorio = repositorio
    }

    /**
     * Descarga los capítulos de la temporada indicada desde TMDB.
     *
     * @param idTmdb Identificador TMDB de la serie.
     * @param numeroTemporada Número de temporada.
     * @return Arreglo de Episodio.
     * @throws Error si falla la consulta.
     */
    func ejecutar(idTmdb: Int, numeroTemporada: Int) async throws -> [Episodio] {
        try await repositorio.obtenerEpisodiosTemporada(idTmdb: idTmdb, numeroTemporada: numeroTemporada)
    }
}
