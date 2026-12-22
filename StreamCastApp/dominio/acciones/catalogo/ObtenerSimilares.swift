import Foundation

/// Caso de uso para obtener películas o series similares a un título dado en TMDB.
final class ObtenerSimilares {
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
     * Consulta títulos similares en TMDB.
     *
     * @param idTmdb Identificador TMDB de referencia.
     * @param esSerie Indica si es serie o película.
     * @return Arreglo de ElementoMedia similares.
     * @throws Error si falla la consulta.
     */
    func ejecutar(idTmdb: Int, esSerie: Bool) async throws -> [ElementoMedia] {
        try await repositorio.obtenerSimilares(idTmdb: idTmdb, esSerie: esSerie)
    }
}
