import Foundation

/// Repositorio encargado de la autenticación, cierre de sesión y lectura del usuario autenticado.
@MainActor
final class RepositorioAutenticacion {
    private let supabase: ClienteSupabase

    /**
     * Inicializa el repositorio de autenticación inyectando el cliente observable de Supabase.
     *
     * @param supabase Instancia ClienteSupabase compartida.
     */
    init(supabase: ClienteSupabase = .compartido) {
        self.supabase = supabase
    }

    /**
     * Indica si existe actualmente una sesión de usuario válida iniciada.
     *
     * @return true si hay usuario autenticado; false en caso contrario.
     */
    func comprobarSesionActiva() -> Bool {
        supabase.sesionIniciada && supabase.idUsuario != nil
    }

    /**
     * Devuelve el perfil del usuario autenticado actualmente.
     *
     * @return Instancia PerfilUsuario o nil si no hay sesión.
     */
    func obtenerUsuarioActual() -> PerfilUsuario? {
        supabase.usuarioActual
    }

    /**
     * Inicia sesión mediante correo y contraseña contra Supabase Auth.
     *
     * @param correo Correo electrónico de la cuenta.
     * @param contrasena Contraseña del usuario.
     * @return Perfil PerfilUsuario autenticado.
     * @throws Error si fallan las credenciales o la red.
     */
    func iniciarSesion(correo: String, contrasena: String) async throws -> PerfilUsuario {
        try await supabase.iniciarSesion(correo: correo, contrasena: contrasena)
    }

    /**
     * Registra una nueva cuenta de usuario en Supabase Auth y crea su perfil.
     *
     * @param correo Correo electrónico de registro.
     * @param contrasena Contraseña elegida.
     * @param nombreCompleto Nombre completo visible.
     * @param nombreUsuario Alias único de usuario.
     * @return Perfil PerfilUsuario creado.
     * @throws Error si falla el registro o el alias ya existe.
     */
    func registrarse(correo: String, contrasena: String, nombreCompleto: String, nombreUsuario: String) async throws -> PerfilUsuario {
        try await supabase.registrarse(correo: correo, contrasena: contrasena, nombreCompleto: nombreCompleto, nombreUsuario: nombreUsuario)
    }

    /**
     * Cierra la sesión activa eliminando tokens de Keychain y limpiando el estado de pantallas.
     */
    func cerrarSesion() {
        supabase.cerrarSesion()
    }
}
