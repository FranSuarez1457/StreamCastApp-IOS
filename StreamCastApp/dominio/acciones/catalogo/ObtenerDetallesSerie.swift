import Foundation

/// Caso de uso para obtener la ficha detallada y listado de temporadas de una serie en TMDB.
final class ObtenerDetallesSerie {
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
     * Descarga sinopsis, géneros, año y temporadas válidas de una serie.
     *
     * @param idTmdb Identificador numérico TMDB de la serie.
     * @return Estructura DetallesSerie.
     * @throws Error si falla la consulta.
     */
    func ejecutar(idTmdb: Int) async throws -> DetallesSerie {
        try await repositorio.obtenerDetallesSerie(idTmdb: idTmdb)
    }
}
