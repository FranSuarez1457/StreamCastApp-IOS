import Foundation

/// Caso de uso para listar todas las listas personalizadas de la cuenta autenticada.
@MainActor
final class ObtenerListasUsuario {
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
     * Descarga las listas propias del usuario junto con su conteo de elementos.
     *
     * @return Arreglo de RegistroListaUsuario.
     * @throws Error si falla la consulta.
     */
    func ejecutar() async throws -> [RegistroListaUsuario] {
        try await repositorio.obtenerListasUsuario()
    }
}
