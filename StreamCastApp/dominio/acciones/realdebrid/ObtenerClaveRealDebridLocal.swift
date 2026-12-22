import Foundation

/// Caso de uso síncrono que lee la API Key de Real-Debrid guardada en el Keychain local.
@MainActor
final class ObtenerClaveRealDebridLocal {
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
     * Devuelve la clave de Real-Debrid local sin realizar llamadas de red.
     *
     * @return Clave de Real-Debrid o nil si no está configurada.
     */
    func ejecutar() -> String? {
        repositorio.obtenerClaveLocal()
    }
}
