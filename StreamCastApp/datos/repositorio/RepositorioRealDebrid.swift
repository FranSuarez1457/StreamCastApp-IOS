import Foundation

/// Repositorio encargado de consultar y guardar la API Key de Real-Debrid tanto en Keychain local como en Supabase.
@MainActor
final class RepositorioRealDebrid {
    static let compartido = RepositorioRealDebrid()
    private let supabase: ClienteSupabase

    /**
     * Inicializa el repositorio de Real-Debrid inyectando el cliente Supabase.
     *
     * @param supabase Instancia ClienteSupabase compartida.
     */
    init(supabase: ClienteSupabase = .compartido) {
        self.supabase = supabase
    }

    /**
     * Obtiene de forma síncrona la clave de Real-Debrid almacenada localmente en Keychain.
     *
     * @return Clave de Real-Debrid local o nil si no está configurada.
     */
    func obtenerClaveLocal() -> String? {
        supabase.claveRealDebrid ?? supabase.almacen.claveRealDebrid
    }

    /**
     * Descarga y sincroniza la clave de Real-Debrid desde la tabla profiles de Supabase.
     *
     * @return Clave sincronizada o nil si no existe.
     * @throws Error si falla la consulta remota.
     */
    func obtenerClaveRemota() async throws -> String? {
        try await supabase.obtenerClaveRealDebrid()
    }

    /**
     * Guarda una nueva API Key de Real-Debrid en Supabase y Keychain.
     *
     * @param clave Token API de Real-Debrid.
     * @throws Error si falla la escritura en Supabase.
     */
    func guardarClave(_ clave: String) async throws {
        try await supabase.guardarClaveRealDebrid(clave)
    }
}
