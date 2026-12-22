import Foundation

/// Caso de uso para obtener el identificador externo IMDb ("tt...") asociado a un título TMDB.
final class ObtenerIdImdb {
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
     * Consulta el IMDb ID externo de una película o serie.
     *
     * @param idTmdb Identificador numérico TMDB.
     * @param esSerie Indica si es serie o película.
     * @return Cadena IMDb ID o nil si no existe.
     * @throws Error si falla la consulta.
     */
    func ejecutar(idTmdb: Int, esSerie: Bool) async throws -> String? {
        try await repositorio.obtenerIdImdb(idTmdb: idTmdb, esSerie: esSerie)
    }
}
