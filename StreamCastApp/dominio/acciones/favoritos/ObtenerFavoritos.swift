import Foundation

/// Caso de uso para consultar todos los títulos guardados en "Mi Lista" del usuario actual.
@MainActor
final class ObtenerFavoritos {
    private let repositorio: RepositorioFavoritos

    /**
     * Inicializa el caso de uso con el repositorio de favoritos.
     *
     * @param repositorio Instancia RepositorioFavoritos.
     */
    init(repositorio: RepositorioFavoritos) {
        self.repositorio = repositorio
    }

    /**
     * Descarga desde Supabase la lista de favoritos de la cuenta activa.
     *
     * @return Arreglo de ElementoMedia favoritos.
     * @throws Error si falla la consulta.
     */
    func ejecutar() async throws -> [ElementoMedia] {
        try await repositorio.obtenerFavoritos()
    }
}
