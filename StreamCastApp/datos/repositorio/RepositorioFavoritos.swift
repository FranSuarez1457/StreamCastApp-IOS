import Foundation

/// Repositorio encargado de consultar, añadir y eliminar títulos de "Mi Lista" (favoritos) en Supabase.
@MainActor
final class RepositorioFavoritos {
    static let compartido = RepositorioFavoritos()
    private let supabase: ClienteSupabase

    /**
     * Inicializa el repositorio de favoritos inyectando el cliente Supabase.
     *
     * @param supabase Instancia ClienteSupabase compartida.
     */
    init(supabase: ClienteSupabase = .compartido) {
        self.supabase = supabase
    }

    /**
     * Obtiene todos los títulos guardados en "Mi Lista" de la cuenta activa.
     *
     * @return Arreglo de ElementoMedia favoritos.
     * @throws Error si falla la consulta remota.
     */
    func obtenerFavoritos() async throws -> [ElementoMedia] {
        let favoritos = try await supabase.obtenerFavoritos()
        return await LocalizadorTitulosTmdb.compartido.localizarElementos(favoritos)
    }

    /**
     * Añade o actualiza un título en "Mi Lista".
     *
     * @param elemento Elemento ElementoMedia a guardar.
     * @throws Error si falla la escritura remota.
     */
    func agregarFavorito(_ elemento: ElementoMedia) async throws {
        try await supabase.agregarFavorito(elemento)
    }

    /**
     * Elimina un título de "Mi Lista".
     *
     * @param idMedio Identificador o enlace del contenido.
     * @param titulo Título opcional para respaldo de coincidencia.
     * @throws Error si falla el borrado remoto.
     */
    func eliminarFavorito(idMedio: String, titulo: String? = nil) async throws {
        try await supabase.eliminarFavorito(idMedio: idMedio, titulo: titulo)
    }
}
