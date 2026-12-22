import Foundation

/// Caso de uso para obtener la selección de películas mejor valoradas ("Joyas Aclamadas").
final class ObtenerPeliculasMejorValoradas {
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
     * Descarga una página de películas mejor valoradas en TMDB.
     *
     * @param pagina Número de página (por defecto 1).
     * @return Arreglo de ElementoMedia mejor valorados.
     * @throws Error si falla la consulta.
     */
    func ejecutar(pagina: Int = 1) async throws -> [ElementoMedia] {
        try await repositorio.obtenerPeliculasMejorValoradas(pagina: pagina)
    }
}
