import Foundation

/// Ejecutor HTTP base para peticiones GET a la API v3 de TMDB con autenticación automática por api_key.
final class EjecutorHttpTmdb {
    private let sesion: URLSession = {
        let configuracion = URLSessionConfiguration.default
        configuracion.timeoutIntervalForRequest = 15
        configuracion.timeoutIntervalForResource = 25
        return URLSession(configuration: configuracion)
    }()

    /**
     * Realiza una petición GET a un endpoint de TMDB adjuntando la api_key y deserializando la respuesta JSON.
     *
     * @param ruta Ruta relativa del endpoint TMDB (por ejemplo, "/movie/popular").
     * @param parametros Parámetros adicionales de consulta (idioma, página, filtros).
     * @return Diccionario JSON deserializado con la respuesta del servidor.
     * @throws URLError si la URL es inválida, el estado HTTP no es 2xx o el JSON no es válido.
     */
    func obtenerJSON(ruta: String, parametros: [URLQueryItem] = []) async throws -> [String: Any] {
        var componentes = URLComponents(string: "\(Constantes.urlBaseTmdb)\(ruta)")!
        var elementos = parametros
        elementos.append(URLQueryItem(name: "api_key", value: Constantes.claveApiTmdb))
        componentes.queryItems = elementos

        guard let url = componentes.url else { throw URLError(.badURL) }

        let (datos, respuesta) = try await sesion.data(from: url)
        guard let http = respuesta as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        guard let json = try JSONSerialization.jsonObject(with: datos) as? [String: Any] else {
            throw URLError(.cannotParseResponse)
        }
        return json
    }
}
