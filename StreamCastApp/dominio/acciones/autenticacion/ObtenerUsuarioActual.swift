import Foundation

/// Caso de uso que obtiene el perfil del usuario actualmente autenticado.
@MainActor
final class ObtenerUsuarioActual {
    private let repositorio: RepositorioAutenticacion

    /**
     * Inicializa el caso de uso con el repositorio de autenticación.
     *
     * @param repositorio Instancia RepositorioAutenticacion.
     */
    init(repositorio: RepositorioAutenticacion) {
        self.repositorio = repositorio
    }

    /**
     * Devuelve el PerfilUsuario activo o nil si no existe sesión iniciada.
     *
     * @return PerfilUsuario actual o nil.
     */
    func ejecutar() -> PerfilUsuario? {
        repositorio.obtenerUsuarioActual()
    }
}
