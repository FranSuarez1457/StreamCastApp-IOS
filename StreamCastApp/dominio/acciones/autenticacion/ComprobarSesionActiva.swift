import Foundation

/// Caso de uso que comprueba si existe una sesión autenticada válida en el dispositivo.
@MainActor
final class ComprobarSesionActiva {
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
     * Verifica si hay un usuario autenticado con sesión vigente.
     *
     * @return true si la sesión está activa; false en caso contrario.
     */
    func ejecutar() -> Bool {
        repositorio.comprobarSesionActiva()
    }
}
