import Foundation

/// Caso de uso para registrar una nueva cuenta en Supabase Auth y crear su perfil.
@MainActor
final class Registrarse {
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
     * Registra una nueva cuenta validando el alias y autenticando al usuario.
     *
     * @param correo Correo electrónico de registro.
     * @param contrasena Contraseña elegida.
     * @param nombreCompleto Nombre completo visible.
     * @param nombreUsuario Alias único de usuario.
     * @return Perfil PerfilUsuario recién creado.
     * @throws Error si el alias existe o falla el registro.
     */
    func ejecutar(correo: String, contrasena: String, nombreCompleto: String, nombreUsuario: String) async throws -> PerfilUsuario {
        try await repositorio.registrarse(correo: correo, contrasena: contrasena, nombreCompleto: nombreCompleto, nombreUsuario: nombreUsuario)
    }
}
