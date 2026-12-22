import Foundation

/// Constantes globales de configuración de la aplicación cargando las claves de API desde Secretos.plist (excluido de Git).
enum Constantes {
    private static let secretosLocales: [String: String] = {
        guard let url = Bundle.main.url(forResource: "Secretos", withExtension: "plist"),
              let diccionario = NSDictionary(contentsOf: url) as? [String: String] else {
            return [:]
        }
        return diccionario
    }()

    /**
     * Lee un valor de configuración desde Secretos.plist o desde las variables de entorno del proceso.
     *
     * @param clave Nombre de la clave de configuración (por ejemplo, "TMDB_API_KEY").
     * @return Valor configurado sin espacios sobrantes, o cadena vacía si no se ha definido.
     */
    private static func obtenerSecreto(_ clave: String) -> String {
        if let desdePlist = secretosLocales[clave]?.trimmingCharacters(in: .whitespacesAndNewlines), !desdePlist.isEmpty {
            return desdePlist
        }
        return ProcessInfo.processInfo.environment[clave]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    // TMDB
    static let claveApiTmdb = obtenerSecreto("TMDB_API_KEY")
    static let urlBaseTmdb = "https://api.themoviedb.org/3"
    static let urlBaseImagenTmdb = "https://image.tmdb.org/t/p/w500"
    static let urlBaseFondoTmdb = "https://image.tmdb.org/t/p/w780"

    // Supabase
    static let urlSupabase = obtenerSecreto("SUPABASE_URL")
    static let claveAnonSupabase = obtenerSecreto("SUPABASE_ANON_KEY")

    // Límites de descargas offline
    static let maximoDescargasActivas = 5
    static let bytesLibresMinimosRequeridos: Int64 = 1_500_000_000
}
