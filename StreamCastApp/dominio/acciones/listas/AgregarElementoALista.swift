import Foundation

/// Caso de uso para añadir una película o serie a una lista personalizada del usuario.
@MainActor
final class AgregarElementoALista {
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
     * Inserta el título indicado dentro de la lista personalizada en Supabase.
     *
     * @param idLista Identificador de la lista destino.
     * @param elemento Elemento ElementoMedia a añadir.
     * @throws Error si falla la escritura.
     */
    func ejecutar(idLista: String, elemento: ElementoMedia) async throws {
        try await repositorio.agregarElementoALista(idLista: idLista, elemento: elemento)
    }
}
