import Foundation

/// Caso de uso encargado de cerrar la sesión activa del usuario y limpiar cachés de cuenta.
@MainActor
final class CerrarSesion {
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
     * Ejecuta el cierre de sesión borrando los tokens del Keychain y reiniciando las pantallas.
     */
    func ejecutar() {
        repositorio.cerrarSesion()
    }
}
