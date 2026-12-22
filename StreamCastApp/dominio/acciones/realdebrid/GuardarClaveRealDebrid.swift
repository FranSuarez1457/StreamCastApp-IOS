import Foundation

/// Caso de uso para guardar la API Key de Real-Debrid en Supabase y Keychain.
@MainActor
final class GuardarClaveRealDebrid {
    private let repositorio: RepositorioRealDebrid

    /**
     * Inicializa el caso de uso con el repositorio de Real-Debrid.
     *
     * @param repositorio Instancia RepositorioRealDebrid.
     */
    init(repositorio: RepositorioRealDebrid) {
        self.repositorio = repositorio
    }

    /**
     * Persiste la API Key de Real-Debrid proporcionada por el usuario.
     *
     * @param clave Token API de Real-Debrid.
     * @throws Error si falla el guardado en Supabase.
     */
    func ejecutar(_ clave: String) async throws {
        try await repositorio.guardarClave(clave)
    }
}
