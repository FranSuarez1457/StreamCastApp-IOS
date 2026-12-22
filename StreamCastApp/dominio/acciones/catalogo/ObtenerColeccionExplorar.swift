import Foundation

/// Caso de uso para obtener y deduplicar los títulos pertenecientes a una colección editorial de Explorar.
final class ObtenerColeccionExplorar {
    private let repositorio: RepositorioCatalogo

    /**
     * Inicializa el caso de uso con el repositorio de catálogo.
     *
     * @param repositorio Instancia RepositorioCatalogo.
     */
    init(repositorio: RepositorioCatalogo) {
        self.repositorio = repositorio
    }

    /**
     * Consulta los títulos de una colección curada (sagas, estudios, géneros o festividades).
     *
     * @param coleccion Definición ColeccionExplorar.
     * @param pagina Número de página.
     * @return Arreglo único de ElementoMedia de la colección.
     * @throws Error si falla la consulta.
     */
    func ejecutar(coleccion: ColeccionExplorar, pagina: Int = 1) async throws -> [ElementoMedia] {
        try await repositorio.obtenerColeccionExplorar(coleccion: coleccion, pagina: pagina)
    }
}
