import Foundation

/// Caso de uso para obtener títulos recomendados por TMDB a partir de una película o serie.
final class ObtenerRecomendaciones {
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
     * Consulta recomendaciones personalizadas en TMDB para el título de referencia.
     *
     * @param idTmdb Identificador TMDB de referencia.
     * @param esSerie Indica si es serie o película.
     * @return Arreglo de ElementoMedia recomendados.
     * @throws Error si falla la consulta.
     */
    func ejecutar(idTmdb: Int, esSerie: Bool) async throws -> [ElementoMedia] {
        try await repositorio.obtenerRecomendaciones(idTmdb: idTmdb, esSerie: esSerie)
    }
}
