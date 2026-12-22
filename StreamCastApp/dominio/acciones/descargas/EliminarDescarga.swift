import Foundation

/// Caso de uso para cancelar una descarga en curso, borrar su archivo local y retirar su registro de SQLite.
@MainActor
final class EliminarDescarga {
    private let repositorio: RepositorioDescargas

    /**
     * Inicializa el caso de uso con el repositorio de descargas.
     *
     * @param repositorio Instancia RepositorioDescargas.
     */
    init(repositorio: RepositorioDescargas) {
        self.repositorio = repositorio
    }

    /**
     * Elimina la descarga indicada del disco y de la base de datos local.
     *
     * @param descarga Entidad EntidadDescarga a borrar.
     */
    func ejecutar(_ descarga: EntidadDescarga) {
        repositorio.eliminarDescarga(descarga)
    }
}
