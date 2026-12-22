import Foundation

/// Caso de uso para marcar una película o serie como vista en Supabase y SQLite, retirándola de Continuar viendo.
@MainActor
final class MarcarComoVisto {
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
     * Persiste el título como visto para la cuenta activa.
     *
     * @param elemento Elemento ElementoMedia completado.
     * @throws Error si falla la escritura en Supabase.
     */
    func ejecutar(elemento: ElementoMedia) async throws {
        try await repositorio.marcarComoVisto(elemento: elemento)
    }
}
