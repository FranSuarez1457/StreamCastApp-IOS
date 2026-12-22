import Foundation

/// Caso de uso para convertir un hashInfo magnet en un enlace HTTPS directo mediante Real-Debrid.
final class ResolverTorrentRealDebrid {
    private let repositorio: RepositorioStreams

    /**
     * Inicializa el caso de uso con el repositorio de streams.
     *
     * @param repositorio Instancia RepositorioStreams.
     */
    init(repositorio: RepositorioStreams) {
        self.repositorio = repositorio
    }

    /**
     * Resuelve el torrent indicado a través de la API REST de Real-Debrid.
     *
     * @param hashInfo Hash BTIH del torrent.
     * @param claveApi Token personal de Real-Debrid.
     * @return URL HTTPS directa lista para reproducción o descarga.
     * @throws NSError si falta la API Key o falla Real-Debrid.
     */
    func ejecutar(hashInfo: String, claveApi: String) async throws -> String {
        try await repositorio.resolverTorrentViaRealDebrid(hashInfo: hashInfo, claveApi: claveApi)
    }
}
