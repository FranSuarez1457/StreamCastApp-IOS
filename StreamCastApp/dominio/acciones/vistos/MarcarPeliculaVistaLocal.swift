import Foundation

/// Caso de uso para marcar una película como vista directamente en la base de datos SQLite local.
@MainActor
final class MarcarPeliculaVistaLocal {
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
     * Actualiza la entidad local de la película marcándola como vista y reiniciando su progreso.
     *
     * @param elemento Elemento ElementoMedia a marcar localmente.
     */
    func ejecutar(elemento: ElementoMedia) {
        repositorio.marcarPeliculaVistaLocal(elemento: elemento)
    }
}
