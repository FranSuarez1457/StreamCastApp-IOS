import Foundation

/// Caso de uso para obtener el historial de películas y series marcadas como vistas por la cuenta activa.
@MainActor
final class ObtenerVistos {
    private let repositorio: RepositorioVistos

    /**
     * Inicializa el caso de uso con el repositorio de vistos.
     *
     * @param repositorio Instancia RepositorioVistos.
     */
    init(repositorio: RepositorioVistos) {
        self.repositorio = repositorio
    }

    /**
     * Descarga desde Supabase (con respaldo en caché local) el historial de títulos vistos.
     *
     * @return Arreglo de ElementoMedia vistos.
     * @throws Error si falla de forma irrecuperable.
     */
    func ejecutar() async throws -> [ElementoMedia] {
        try await repositorio.obtenerVistos()
    }
}
