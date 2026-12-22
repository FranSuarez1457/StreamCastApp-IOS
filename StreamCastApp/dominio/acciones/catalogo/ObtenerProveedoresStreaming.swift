import Foundation

/// Caso de uso para consultar en qué plataformas OTT de España está disponible un título.
final class ObtenerProveedoresStreaming {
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
     * Obtiene los nombres comerciales de proveedores de streaming en región ES.
     *
     * @param idTmdb Identificador TMDB del título.
     * @param esSerie Indica si es serie o película.
     * @return Arreglo de nombres de plataformas.
     * @throws Error si falla la consulta.
     */
    func ejecutar(idTmdb: Int, esSerie: Bool) async throws -> [String] {
        try await repositorio.obtenerProveedoresVisualizacion(idTmdb: idTmdb, esSerie: esSerie)
    }
}
