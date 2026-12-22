import Foundation

/// Caso de uso para autenticar a un usuario mediante correo y contraseña en Supabase Auth.
@MainActor
final class IniciarSesion {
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
     * Inicia sesión con las credenciales proporcionadas y devuelve el perfil autenticado.
     *
     * @param correo Correo electrónico del usuario.
     * @param contrasena Contraseña de acceso.
     * @return Perfil PerfilUsuario autenticado.
     * @throws Error si las credenciales son incorrectas o falla la red.
     */
    func ejecutar(correo: String, contrasena: String) async throws -> PerfilUsuario {
        try await repositorio.iniciarSesion(correo: correo, contrasena: contrasena)
    }
}
