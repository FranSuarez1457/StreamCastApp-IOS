import Foundation

/// Caso de uso para obtener los elementos multimedia contenidos en una lista personalizada.
@MainActor
final class ObtenerElementosLista {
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
     * Consulta los títulos incluidos dentro de la lista indicada.
     *
     * @param idLista Identificador de la lista.
     * @return Arreglo de ElementoMedia de la lista.
     * @throws Error si falla la consulta.
     */
    func ejecutar(idLista: String) async throws -> [ElementoMedia] {
        try await repositorio.obtenerElementosLista(idLista: idLista)
    }
}
