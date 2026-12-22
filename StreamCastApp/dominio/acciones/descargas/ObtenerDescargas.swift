import Foundation

/// Caso de uso para obtener el listado actualizado de descargas locales almacenadas en SQLite.
@MainActor
final class ObtenerDescargas {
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
     * Sincroniza disco y SQLite y devuelve todas las descargas disponibles.
     *
     * @return Arreglo de EntidadDescarga ordenados por fecha descendente.
     */
    func ejecutar() -> [EntidadDescarga] {
        repositorio.actualizarDescargas()
        return repositorio.descargas
    }
}
