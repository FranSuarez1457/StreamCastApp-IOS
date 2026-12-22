import Foundation

/// Fuente remota TMDB especializada en búsqueda multi-entidad por texto libre y resolución de títulos heredados.
final class FuenteDatosBusquedaTmdb {
    private let http: EjecutorHttpTmdb

    /**
     * Inicializa la fuente de búsqueda TMDB con el ejecutor HTTP base.
     *
     * @param http Ejecutor HTTP EjecutorHttpTmdb.
     */
    init(http: EjecutorHttpTmdb) {
        self.http = http
    }

    /**
     * Realiza una búsqueda multi-entidad (películas y series) por texto libre en TMDB.
     *
     * @param consulta Cadena de búsqueda introducida por el usuario.
     * @param pagina Número de página de resultados (por defecto 1).
     * @return Arreglo paginado de ElementoMedia coincidentes.
     * @throws Error de red o parseo si falla la llamada a TMDB.
     */
    func buscarMulti(consulta: String, pagina: Int = 1) async throws -> [ElementoMedia] {
        let json = try await http.obtenerJSON(
            ruta: "/search/multi",
            parametros: [
                URLQueryItem(name: "query", value: consulta),
                URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual()),
                URLQueryItem(name: "page", value: "\(pagina)")
            ]
        )
        return MapeadorJsonTmdb.parsearListaMultimedia(json)
    }

    /**
     * Busca en TMDB la coincidencia exacta por título y tipo como respaldo para filas legadas sin ID numérico.
     *
     * @param titulo Título del contenido a localizar.
     * @param esSerie Indica si debe buscarse en series (/search/tv) o películas (/search/movie).
     * @return ElementoMedia resuelto desde TMDB, o nil si no se encuentra coincidencia.
     */
    func resolverElementoPorTitulo(titulo: String, esSerie: Bool) async -> ElementoMedia? {
        let tituloLimpio = titulo.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tituloLimpio.isEmpty else { return nil }
        let rutaEndpoint = esSerie ? "/search/tv" : "/search/movie"
        guard let json = try? await http.obtenerJSON(
            ruta: rutaEndpoint,
            parametros: [
                URLQueryItem(name: "query", value: tituloLimpio),
                URLQueryItem(name: "language", value: GestorIdioma.codigoTmdbActual()),
                URLQueryItem(name: "page", value: "1")
            ]
        ) else {
            return nil
        }
        let candidatos = MapeadorJsonTmdb.parsearListaMultimedia(json, tipoForzado: esSerie ? "serie" : "movie")
        return candidatos.first { $0.titulo.caseInsensitiveCompare(tituloLimpio) == .orderedSame } ?? candidatos.first
    }
}
