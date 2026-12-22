import Foundation

/// Caso de uso para obtener las series populares/tendencia en TMDB.
final class ObtenerSeriesTendencia {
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
     * Descarga una página de series populares.
     *
     * @param pagina Número de página (por defecto 1).
     * @return Arreglo de ElementoMedia de tipo serie.
     * @throws Error si falla la consulta.
     */
    func ejecutar(pagina: Int = 1) async throws -> [ElementoMedia] {
        try await repositorio.obtenerSeriesPopulares(pagina: pagina)
    }
}
