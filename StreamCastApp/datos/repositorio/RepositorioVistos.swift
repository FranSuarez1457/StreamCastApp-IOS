import Foundation

/// Repositorio encargado del historial de películas, series y episodios vistos (SQLite + Supabase).
@MainActor
final class RepositorioVistos {
    static let compartido = RepositorioVistos()

    private let supabase: ClienteSupabase
    private let local: FuenteDatosLocalMedia

    /**
     * Inicializa el repositorio de vistos inyectando el cliente Supabase y la fuente local SQLite.
     *
     * @param supabase Instancia ClienteSupabase compartida.
     * @param local Instancia FuenteDatosLocalMedia compartida.
     */
    init(supabase: ClienteSupabase = .compartido, local: FuenteDatosLocalMedia = .compartido) {
        self.supabase = supabase
        self.local = local
    }

    /**
     * Obtiene el historial remoto (con respaldo en caché) de títulos marcados como vistos.
     *
     * @return Arreglo de ElementoMedia vistos.
     * @throws Error si falla de forma irrecuperable.
     */
    func obtenerVistos() async throws -> [ElementoMedia] {
        let vistos = try await supabase.obtenerVistos()
        return await LocalizadorTitulosTmdb.compartido.localizarElementos(vistos)
    }

    /**
     * Marca una película o serie como vista en Supabase y SQLite, retirándola de Continuar viendo.
     *
     * @param elemento Elemento ElementoMedia completado por el usuario.
     * @throws Error si falla el guardado en Supabase.
     */
    func marcarComoVisto(elemento: ElementoMedia) async throws {
        guard let uid = supabase.idUsuario, !uid.isEmpty else {
            throw URLError(.userAuthenticationRequired)
        }

        try await supabase.agregarVisto(elemento)
        marcarPeliculaVistaLocal(elemento: elemento)
        try? await supabase.eliminarContinuarViendo(idMedio: elemento.idTmdb.map(String.init) ?? elemento.claveRemota)
    }

    /**
     * Retira un título del historial de vistos en Supabase.
     *
     * @param idMedio Identificador o enlace del contenido.
     * @param titulo Título opcional para coincidencia adicional.
     * @throws Error si falla la eliminación remota.
     */
    func desmarcarComoVisto(idMedio: String, titulo: String? = nil) async throws {
        try await supabase.eliminarVisto(idMedio: idMedio, titulo: titulo)
    }

    /**
     * Marca una película como vista únicamente en el almacenamiento local SQLite de la cuenta activa.
     *
     * @param elemento Elemento ElementoMedia a marcar localmente.
     */
    func marcarPeliculaVistaLocal(elemento: ElementoMedia) {
        guard let uid = supabase.idUsuario, !uid.isEmpty else { return }
        let clavesALimpiar = Set([elemento.id, elemento.claveRemota, elemento.idTmdb.map(String.init)].compactMap { $0 }.filter { !$0.isEmpty })
        for clave in clavesALimpiar {
            var entidad = local.obtenerMedio(porId: clave, para: uid) ?? EntidadMedia(idMedio: clave)
            entidad.estaVisto = true
            entidad.posicionActualMs = 0
            entidad.minutoActual = 0
            local.guardarMedio(entidad, para: uid)
        }
    }

    /**
     * Marca o desmarca un episodio concreto como visto en SQLite para la cuenta activa.
     *
     * @param idEpisodio Identificador canónico del episodio ("<idSerie>_s<temp>_e<ep>").
     * @param visto true para marcar como visto; false para desmarcar.
     */
    func marcarEpisodioVistoLocal(idEpisodio: String, visto: Bool) {
        local.establecerEpisodioVisto(idEpisodio: idEpisodio, visto: visto)
    }

    /**
     * Consulta si un episodio concreto está marcado como visto en SQLite para la cuenta activa.
     *
     * @param idEpisodio Identificador canónico del episodio.
     * @return true si el episodio consta como visto; false en caso contrario.
     */
    func esEpisodioVistoLocal(idEpisodio: String) -> Bool {
        local.esEpisodioVisto(idEpisodio: idEpisodio)
    }

    /**
     * Obtiene el conjunto de todos los episodios marcados como vistos en SQLite para la cuenta activa.
     *
     * @return Conjunto Set de identificadores de episodios vistos.
     */
    func obtenerEpisodiosVistosLocales() -> Set<String> {
        local.obtenerEpisodiosVistos()
    }
}
