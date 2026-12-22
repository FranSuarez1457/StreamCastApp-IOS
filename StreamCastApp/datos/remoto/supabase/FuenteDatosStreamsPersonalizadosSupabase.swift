import Foundation

/// Servicio dedicado a consultar los enlaces privados activos en la tabla `custom_streams` de Supabase.
@MainActor
final class FuenteDatosStreamsPersonalizadosSupabase {
    private let http: ClienteHttpSupabase

    /**
     * Inicializa el servicio de streams propios con el cliente HTTP de Supabase.
     *
     * @param http Cliente HTTP ClienteHttpSupabase.
     */
    init(http: ClienteHttpSupabase) {
        self.http = http
    }

    /**
     * Consulta los streams privados activos filtrados por película o episodio (por IMDb ID o TMDB ID).
     *
     * @param idImdb Identificador IMDb opcional del contenido.
     * @param idTmdb Identificador numérico TMDB opcional (se usa si no hay idImdb).
     * @param tipoMedio Tipo de medio ("movie" o "serie").
     * @param temporada Número de temporada opcional (solo para series).
     * @param episodio Número de episodio opcional (solo para series).
     * @return Arreglo de RegistroStreamPropio activos encontrados.
     * @throws Error de red si falla la consulta HTTP.
     */
    func obtenerStreamsPropios(
        idImdb: String?,
        idTmdb: Int?,
        tipoMedio: String,
        temporada: Int?,
        episodio: Int?
    ) async throws -> [RegistroStreamPropio] {
        var filtros: [String] = ["active=eq.true"]
        if let idImdb, !idImdb.isEmpty {
            filtros.append("imdb_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(idImdb))")
        } else if let idTmdb {
            filtros.append("tmdb_id=eq.\(idTmdb)")
        } else {
            return []
        }
        if let temporada { filtros.append("season=eq.\(temporada)") }
        if let episodio { filtros.append("episode=eq.\(episodio)") }

        let peticion = try http.crearPeticion(
            ruta: "/rest/v1/custom_streams?\(filtros.joined(separator: "&"))&select=*",
            usarTokenUsuario: false
        )
        let (objeto, resp) = try await http.ejecutarJSON(peticion)
        guard (200..<300).contains(resp.statusCode), let arr = objeto as? [[String: Any]] else { return [] }
        return arr.compactMap { fila in
            guard let url = fila["stream_url"] as? String, !url.isEmpty else { return nil }
            return RegistroStreamPropio(
                id: (fila["id"] as? NSNumber)?.int64Value ?? 0,
                idImdb: fila["imdb_id"] as? String ?? (idImdb ?? ""),
                idTmdb: (fila["tmdb_id"] as? NSNumber)?.intValue,
                tipoMedio: fila["media_type"] as? String ?? tipoMedio,
                temporada: (fila["season"] as? NSNumber)?.intValue,
                episodio: (fila["episode"] as? NSNumber)?.intValue,
                titulo: fila["title"] as? String ?? "Servidor Propio",
                urlStream: url,
                nombreServidor: fila["server_name"] as? String ?? "StreamPlay",
                calidad: fila["quality"] as? String ?? "1080p",
                idioma: fila["language"] as? String ?? "Castellano",
                activo: fila["active"] as? Bool ?? true
            )
        }
    }
}
