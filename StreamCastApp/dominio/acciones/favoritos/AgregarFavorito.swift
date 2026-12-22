import Foundation

/// Caso de uso para añadir una película o serie a "Mi Lista" (favoritos) en Supabase.
@MainActor
final class AgregarFavorito {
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
     * Persiste el elemento indicado en la tabla favorites de la cuenta activa.
     *
     * @param elemento Elemento ElementoMedia a añadir.
     * @throws Error si falla la escritura en Supabase.
     */
    func ejecutar(_ elemento: ElementoMedia) async throws {
        try await repositorio.agregarFavorito(elemento)
    }
}
