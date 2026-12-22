import Foundation

/// Caso de uso para buscar una lista pública compartida por código compartible o UUID.
@MainActor
final class ObtenerListaCompartida {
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
     * Localiza la lista compartida correspondiente al código proporcionado.
     *
     * @param codigoOId Código compartible (por ejemplo, "LST-1A2B3C") o UUID.
     * @return Registro RegistroListaUsuario encontrado o nil.
     * @throws Error si falla la consulta.
     */
    func ejecutar(codigoOId: String) async throws -> RegistroListaUsuario? {
        try await repositorio.obtenerListaCompartida(codigoOId: codigoOId)
    }
}
