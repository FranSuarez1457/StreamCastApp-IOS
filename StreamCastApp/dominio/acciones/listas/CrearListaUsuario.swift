import Foundation

/// Caso de uso para crear una nueva lista personalizada pública en Supabase.
@MainActor
final class CrearListaUsuario {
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
     * Crea una lista con código compartible automático para la cuenta activa.
     *
     * @param nombre Nombre visible de la lista.
     * @param descripcion Descripción opcional.
     * @return Registro RegistroListaUsuario recién creado.
     * @throws Error si falla la creación.
     */
    func ejecutar(nombre: String, descripcion: String) async throws -> RegistroListaUsuario {
        try await repositorio.crearListaUsuario(nombre: nombre, descripcion: descripcion)
    }
}
