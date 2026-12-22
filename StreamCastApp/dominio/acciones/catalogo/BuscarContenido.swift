import Foundation

/// Caso de uso para buscar películas y series por texto libre en TMDB.
final class BuscarContenido {
    private let repositorio: ProtocoloRepositorioCatalogo

    /**
     * Inicializa el caso de uso con un repositorio que cumpla ProtocoloRepositorioCatalogo (real o simulado).
     *
     * @param repositorio Instancia ProtocoloRepositorioCatalogo.
     */
    init(repositorio: ProtocoloRepositorioCatalogo) {
        self.repositorio = repositorio
    }

    /**
     * Ejecuta una búsqueda multi-entidad paginada en TMDB.
     *
     * @param consulta Texto libre de búsqueda.
     * @param pagina Número de página a consultar.
     * @return Arreglo de ElementoMedia coincidentes.
     * @throws Error si falla la llamada a TMDB.
     */
    func ejecutar(consulta: String, pagina: Int = 1) async throws -> [ElementoMedia] {
        try await repositorio.buscarMulti(consulta: consulta, pagina: pagina)
    }
}
