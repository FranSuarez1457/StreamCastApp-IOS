import Foundation

/// Caso de uso para descargar y sincronizar la API Key de Real-Debrid desde Supabase.
@MainActor
final class ObtenerClaveRealDebrid {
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
     * Consulta la clave de Real-Debrid almacenada en el perfil remoto de Supabase.
     *
     * @return Clave de Real-Debrid o nil si no existe.
     * @throws Error si falla la consulta HTTP.
     */
    func ejecutar() async throws -> String? {
        try await repositorio.obtenerClaveRemota()
    }
}
