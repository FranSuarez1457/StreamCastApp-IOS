import Foundation

/// Caso de uso para obtener la ficha detallada de una película en TMDB.
final class ObtenerDetallesCompletosPelicula {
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
     * Descarga sinopsis, géneros, año, duración y valoración de una película.
     *
     * @param idTmdb Identificador numérico TMDB de la película.
     * @return Estructura DetallesPelicula.
     * @throws Error si falla la consulta.
     */
    func ejecutar(idTmdb: Int) async throws -> DetallesPelicula {
        try await repositorio.obtenerDetallesPelicula(idTmdb: idTmdb)
    }
}
