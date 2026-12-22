import Foundation

/// Caso de uso para retirar una película o serie de una lista personalizada del usuario.
@MainActor
final class EliminarElementoDeLista {
    private let repositorio: RepositorioListasUsuario

    /**
     * Inicializa el caso de uso con el repositorio de listas de usuario.
     *
     * @param repositorio Instancia RepositorioListasUsuario.
     */
    init(repositorio: RepositorioListasUsuario) {
        self.repositorio = repositorio
    }

    /**
     * Borra el elemento multimedia de la lista indicada en Supabase.
     *
     * @param idLista Identificador de la lista origen.
     * @param idMedio Identificador del contenido a retirar.
     * @throws Error si falla la eliminación.
     */
    func ejecutar(idLista: String, idMedio: String) async throws {
        try await repositorio.eliminarElementoDeLista(idLista: idLista, idMedio: idMedio)
    }
}
