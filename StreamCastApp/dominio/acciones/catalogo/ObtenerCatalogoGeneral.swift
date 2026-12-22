import Foundation

/// Caso de uso para consultar el catálogo general de películas o series con filtros combinables.
final class ObtenerCatalogoGeneral {
    private let repositorio: ProtocoloRepositorioCatalogo

    /**
     * Inicializa el caso de uso con un repositorio que cumpla ProtocoloRepositorioCatalogo (real o simulado).
     *
     * @param repositorio Instancia ProtocoloRepositorioCatalogo.
     */
    init(repositorio: ProtocoloRepositorioCatalogo) {
        self.repositorio = repositorio
    }

    /**
     * Obtiene una página filtrada del catálogo general de TMDB.
     *
     * @param tipo Tipo de catálogo ("movie" o "tv").
     * @param pagina Número de página.
     * @param orden Criterio de ordenación.
     * @param nombreGenero Género seleccionado.
     * @param nombrePlataforma Plataforma OTT seleccionada.
     * @param nombreFestividad Temática festiva seleccionada.
     * @return Arreglo de ElementoMedia filtrados.
     * @throws Error si falla la consulta.
     */
    func ejecutar(tipo: String, pagina: Int, orden: String, nombreGenero: String, nombrePlataforma: String, nombreFestividad: String) async throws -> [ElementoMedia] {
        try await repositorio.obtenerCatalogoGeneral(
            tipo: tipo,
            pagina: pagina,
            orden: orden,
            nombreGenero: nombreGenero,
            nombrePlataforma: nombrePlataforma,
            nombreFestividad: nombreFestividad
        )
    }
}
