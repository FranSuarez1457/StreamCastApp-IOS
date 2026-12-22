import Foundation

/// Fuente remota dedicada exclusivamente a leer y guardar la API Key de Real-Debrid en la tabla profiles de Supabase.
@MainActor
final class FuenteDatosRealDebridSupabase {
    private let http: EjecutorHttpSupabase
    private let almacen: AlmacenSesion

    /**
     * Inicializa la fuente remota de Real-Debrid con el ejecutor HTTP y el almacén cifrado de sesión.
     *
     * @param http Ejecutor HTTP EjecutorHttpSupabase.
     * @param almacen Almacén cifrado AlmacenSesion.
     */
    init(http: EjecutorHttpSupabase, almacen: AlmacenSesion) {
        self.http = http
        self.almacen = almacen
    }

    /**
     * Consulta la API Key de Real-Debrid desde la tabla profiles de Supabase y la guarda en Keychain.
     *
     * @return Clave limpia de Real-Debrid o nil si no está configurada.
     * @throws Error de red o servidor si falla la consulta HTTP.
     */
    func obtenerClaveRealDebrid() async throws -> String? {
        guard let uid = almacen.idUsuario else { return nil }
        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/profiles?id=eq.\(ConfiguracionSupabase.codificarValorConsulta(uid))&select=real_debrid_key"
        )
        try http.asegurarExito(objeto, resp)
        guard let arr = objeto as? [[String: Any]] else { return almacen.claveRealDebrid }
        let limpia = ((arr.first?["real_debrid_key"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        almacen.guardarClaveRealDebrid(limpia)
        return limpia.isEmpty ? nil : limpia
    }

    /**
     * Actualiza la API Key de Real-Debrid del usuario en la tabla profiles de Supabase y en Keychain.
     *
     * @param clave Token API de Real-Debrid introducido por el usuario.
     * @return Clave limpia guardada, o nil si quedó vacía.
     * @throws Error si no hay sesión o Supabase devuelve un error HTTP.
     */
    func guardarClaveRealDebrid(_ clave: String) async throws -> String? {
        guard let uid = almacen.idUsuario else { throw URLError(.userAuthenticationRequired) }
        let limpia = clave.trimmingCharacters(in: .whitespacesAndNewlines)
        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/profiles?id=eq.\(ConfiguracionSupabase.codificarValorConsulta(uid))",
            metodo: "PATCH",
            cuerpo: ["real_debrid_key": limpia]
        )
        try http.asegurarExito(objeto, resp)
        almacen.guardarClaveRealDebrid(limpia)
        return limpia.isEmpty ? nil : limpia
    }
}
