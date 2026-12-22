import Foundation

/// Caso de uso para eliminar permanentemente una lista personalizada propia y su contenido.
@MainActor
final class EliminarListaUsuario {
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
     * Elimina la lista de la cuenta activa en Supabase.
     *
     * @param idLista Identificador de la lista a borrar.
     * @throws Error si falla el borrado.
     */
    func ejecutar(idLista: String) async throws {
        try await repositorio.eliminarListaUsuario(idLista: idLista)
    }
}
