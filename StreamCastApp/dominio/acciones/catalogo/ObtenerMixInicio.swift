import Foundation

/// Caso de uso que obtiene las tendencias semanales mixtas (películas y series) para el banner de Inicio.
final class ObtenerMixInicio {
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
     * Descarga el listado semanal de tendencias globales de TMDB.
     *
     * @return Arreglo de ElementoMedia en tendencia.
     * @throws Error si falla la consulta.
     */
    func ejecutar() async throws -> [ElementoMedia] {
        try await repositorio.obtenerTendencias()
    }
}
