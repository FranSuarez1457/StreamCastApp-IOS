import Foundation

/// Caso de uso para retirar una película o serie del historial de vistos en Supabase.
@MainActor
final class DesmarcarComoVisto {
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
     * Elimina el título del historial remoto de vistos.
     *
     * @param idMedio Identificador o enlace del contenido.
     * @param titulo Título opcional para respaldo de coincidencia.
     * @throws Error si falla el borrado remoto.
     */
    func ejecutar(idMedio: String, titulo: String? = nil) async throws {
        try await repositorio.desmarcarComoVisto(idMedio: idMedio, titulo: titulo)
    }
}
