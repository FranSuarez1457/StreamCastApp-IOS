import Foundation

/// Caso de uso para consultar el catálogo disponible en España para una plataforma OTT concreta.
final class ObtenerCatalogoPlataforma {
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
     * Obtiene una página filtrada por proveedor OTT, tipo de contenido y género.
     *
     * @param idProveedor Identificador de proveedor TMDB.
     * @param filtroTipo Filtro ("Todo", "Películas" o "Series").
     * @param nombreGenero Género en español.
     * @param pagina Número de página.
     * @return Arreglo de ElementoMedia disponibles en la plataforma.
     * @throws Error si falla la consulta.
     */
    func ejecutar(idProveedor: Int, filtroTipo: String, nombreGenero: String, pagina: Int) async throws -> [ElementoMedia] {
        try await repositorio.obtenerCatalogoFiltrado(idProveedor: idProveedor, filtroTipo: filtroTipo, nombreGenero: nombreGenero, pagina: pagina)
    }
}
