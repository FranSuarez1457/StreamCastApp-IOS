import Foundation

/// Repositorio dedicado a gestionar las listas personalizadas del usuario y listas públicas compartidas en Supabase.
@MainActor
final class RepositorioListasUsuario {
    static let compartido = RepositorioListasUsuario()
    private let supabase: ClienteSupabase

    /**
     * Inicializa el repositorio de listas inyectando el cliente Supabase.
     *
     * @param supabase Instancia ClienteSupabase compartida.
     */
    init(supabase: ClienteSupabase = .compartido) {
        self.supabase = supabase
    }

    /**
     * Obtiene las listas personalizadas de la cuenta activa.
     *
     * @return Arreglo de RegistroListaUsuario.
     * @throws Error si falla la consulta.
     */
    func obtenerListasUsuario() async throws -> [RegistroListaUsuario] {
        try await supabase.obtenerListasUsuario()
    }

    /**
     * Crea una nueva lista personalizada pública.
     *
     * @param nombre Nombre visible de la lista.
     * @param descripcion Descripción opcional.
     * @return Registro RegistroListaUsuario creado.
     * @throws Error si falla la creación.
     */
    func crearListaUsuario(nombre: String, descripcion: String) async throws -> RegistroListaUsuario {
        try await supabase.crearListaUsuario(nombre: nombre, descripcion: descripcion)
    }

    /**
     * Elimina permanentemente una lista personalizada propia.
     *
     * @param idLista Identificador de la lista a eliminar.
     * @throws Error si falla la eliminación.
     */
    func eliminarListaUsuario(idLista: String) async throws {
        try await supabase.eliminarListaUsuario(idLista: idLista)
    }

    /**
     * Obtiene las películas y series contenidas dentro de una lista personalizada.
     *
     * @param idLista Identificador de la lista.
     * @return Arreglo de ElementoMedia contenidos en la lista.
     * @throws Error si falla la consulta.
     */
    func obtenerElementosLista(idLista: String) async throws -> [ElementoMedia] {
        let elementos = try await supabase.obtenerElementosLista(idLista: idLista)
        return await LocalizadorTitulosTmdb.compartido.localizarElementos(elementos)
    }

    /**
     * Añade un elemento multimedia a una lista personalizada.
     *
     * @param idLista Identificador de la lista destino.
     * @param elemento Elemento ElementoMedia a añadir.
     * @throws Error si falla la escritura.
     */
    func agregarElementoALista(idLista: String, elemento: ElementoMedia) async throws {
        try await supabase.agregarMedioALista(idLista: idLista, elemento: elemento)
    }

    /**
     * Retira un elemento multimedia de una lista personalizada.
     *
     * @param idLista Identificador de la lista origen.
     * @param idMedio Identificador del título a quitar.
     * @throws Error si falla la eliminación.
     */
    func eliminarElementoDeLista(idLista: String, idMedio: String) async throws {
        try await supabase.eliminarMedioDeLista(idLista: idLista, idMedio: idMedio)
    }

    /**
     * Localiza una lista compartida mediante su código público o UUID.
     *
     * @param codigoOId Código compartible o UUID.
     * @return Registro RegistroListaUsuario encontrado o nil.
     * @throws Error si falla la consulta.
     */
    func obtenerListaCompartida(codigoOId: String) async throws -> RegistroListaUsuario? {
        try await supabase.obtenerListaCompartida(codigoOId: codigoOId)
    }
}
