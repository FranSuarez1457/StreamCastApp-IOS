import Foundation

/// Caso de uso para marcar, desmarcar o consultar el estado visto de episodios individuales en SQLite.
@MainActor
final class MarcarEpisodioVistoLocal {
    private let repositorio: RepositorioVistos

    /**
     * Inicializa el caso de uso con el repositorio de vistos.
     *
     * @param repositorio Instancia RepositorioVistos.
     */
    init(repositorio: RepositorioVistos) {
        self.repositorio = repositorio
    }

    /**
     * Marca o desmarca un episodio concreto como visto para la cuenta activa.
     *
     * @param idEpisodio Identificador canónico del episodio.
     * @param visto true para marcarlo como visto; false para desmarcarlo.
     */
    func ejecutar(idEpisodio: String, visto: Bool) {
        repositorio.marcarEpisodioVistoLocal(idEpisodio: idEpisodio, visto: visto)
    }

    /**
     * Comprueba si un episodio concreto consta como visto en SQLite.
     *
     * @param idEpisodio Identificador canónico del episodio.
     * @return true si está marcado como visto; false en caso contrario.
     */
    func estaVisto(idEpisodio: String) -> Bool {
        repositorio.esEpisodioVistoLocal(idEpisodio: idEpisodio)
    }

    /**
     * Obtiene el conjunto completo de episodios marcados como vistos por la cuenta activa.
     *
     * @return Conjunto Set de identificadores de episodios vistos.
     */
    func obtenerTodos() -> Set<String> {
        repositorio.obtenerEpisodiosVistosLocales()
    }
}
