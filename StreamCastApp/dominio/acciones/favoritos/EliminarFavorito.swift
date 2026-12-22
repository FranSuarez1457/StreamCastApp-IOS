import Foundation

/// Caso de uso para retirar una película o serie de "Mi Lista" (favoritos) en Supabase.
@MainActor
final class EliminarFavorito {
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
     * Elimina el título de la tabla favorites de Supabase.
     *
     * @param idMedio Identificador o enlace remoto del título.
     * @param titulo Título opcional para coincidencia adicional.
     * @throws Error si falla el borrado remoto.
     */
    func ejecutar(idMedio: String, titulo: String? = nil) async throws {
        try await repositorio.eliminarFavorito(idMedio: idMedio, titulo: titulo)
    }
}
