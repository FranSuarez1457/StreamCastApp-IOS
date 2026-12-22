import Foundation

/// Servicio dedicado al CRUD de la tabla `continue_watching` ("Continuar viendo") en Supabase.
@MainActor
final class FuenteDatosContinuarViendoSupabase {
    private let http: ClienteHttpSupabase
    private let almacen: AlmacenSesionSupabase

    /**
     * Inicializa el servicio de Continuar viendo con el cliente HTTP y el almacén de sesión.
     *
     * @param http Cliente HTTP ClienteHttpSupabase.
     * @param almacen Almacén local AlmacenSesionSupabase.
     */
    init(http: ClienteHttpSupabase, almacen: AlmacenSesionSupabase) {
        self.http = http
        self.almacen = almacen
    }

    /**
     * Obtiene los registros de Continuar viendo de la cuenta activa ordenados por última visualización descendente.
     *
     * @return Arreglo de RegistroContinuarViendo sincronizados en Supabase.
     * @throws Error de red o servidor si falla la consulta HTTP.
     */
    func obtenerContinuarViendo() async throws -> [RegistroContinuarViendo] {
        guard let uid = almacen.idUsuario else { return [] }
        let filtroPerfil = almacen.idPerfilActivo.map { "&profile_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta($0))" } ?? ""
        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/continue_watching?user_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(uid))\(filtroPerfil)&order=last_watched_timestamp.desc&select=*"
        )
        try http.asegurarExito(objeto, resp)
        guard let arr = objeto as? [[String: Any]] else { return [] }
        return arr.compactMap { fila in
            guard let idMedio = AyudanteConsultasSupabase.textoNoVacio(fila["media_id"]) else { return nil }
            let tipoCrudo = AyudanteConsultasSupabase.textoNoVacio(fila["media_type"]) ?? "movie"
            let poster = ElementoMultimedia.normalizarUrlPoster(AyudanteConsultasSupabase.textoNoVacio(fila["poster_url"])) ?? ""
            return RegistroContinuarViendo(
                id: (fila["id"] as? NSNumber)?.int64Value ?? 0,
                idMedio: idMedio,
                titulo: AyudanteConsultasSupabase.textoNoVacio(fila["title"]) ?? "Contenido",
                urlPoster: poster,
                urlVideo: AyudanteConsultasSupabase.textoNoVacio(fila["video_url"]) ?? "",
                tipoMedio: ElementoMultimedia.normalizarTipoMedio(tipoCrudo),
                posicionActualMs: (fila["current_position_ms"] as? NSNumber)?.int64Value ?? 0,
                duracionMs: (fila["duration_ms"] as? NSNumber)?.int64Value ?? 0,
                minutoActual: (fila["current_minute"] as? NSNumber)?.intValue ?? 0,
                temporada: (fila["season"] as? NSNumber)?.intValue,
                episodio: (fila["episode"] as? NSNumber)?.intValue,
                marcaTiempoUltimoVisto: (fila["last_watched_timestamp"] as? NSNumber)?.int64Value ?? 0
            )
        }
    }

    /**
     * Inserta o actualiza el progreso de reproducción en la tabla continue_watching de Supabase.
     *
     * @param registro Registro RegistroContinuarViendo con posición, duración y timestamp actualizados.
     * @throws Error de red o servidor si falla el guardado.
     */
    func guardarContinuarViendo(_ registro: RegistroContinuarViendo) async throws {
        guard let uid = almacen.idUsuario else { throw URLError(.userAuthenticationRequired) }
        var cuerpo: [String: Any] = [
            "user_id": uid,
            "media_id": registro.idMedio,
            "title": registro.titulo,
            "poster_url": registro.urlPoster,
            "video_url": registro.urlVideo,
            "media_type": ElementoMultimedia.normalizarTipoMedio(registro.tipoMedio),
            "current_position_ms": registro.posicionActualMs,
            "duration_ms": registro.duracionMs,
            "current_minute": registro.minutoActual,
            "last_watched_timestamp": registro.marcaTiempoUltimoVisto
        ]
        let pid = almacen.idPerfilActivo
        let filtroPerfil = pid.map { "&profile_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta($0))" } ?? ""
        if let pid { cuerpo["profile_id"] = pid }
        if let temporada = registro.temporada { cuerpo["season"] = temporada }
        if let episodio = registro.episodio { cuerpo["episode"] = episodio }

        let (_, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/continue_watching?on_conflict=user_id,profile_id,media_id",
            metodo: "POST",
            cuerpo: cuerpo,
            cabeceraPrefer: "resolution=merge-duplicates"
        )
        if (200..<300).contains(resp.statusCode) { return }

        let (objPatch, respPatch) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/continue_watching?user_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(uid))\(filtroPerfil)&media_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(registro.idMedio))",
            metodo: "PATCH",
            cuerpo: cuerpo,
            cabeceraPrefer: "return=representation"
        )
        if (200..<300).contains(respPatch.statusCode),
           let actualizadas = objPatch as? [[String: Any]], !actualizadas.isEmpty {
            return
        }

        let (objPost, respPost) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/continue_watching",
            metodo: "POST",
            cuerpo: cuerpo
        )
        try http.asegurarExito(objPost, respPost)
    }

    /**
     * Elimina de continue_watching cualquier registro coincidente (variantes numéricas y `tmdb://`) para la cuenta activa.
     *
     * @param idMedio Identificador del contenido multimedia a retirar.
     * @throws Error de red o servidor si falla la petición DELETE.
     */
    func eliminarContinuarViendo(idMedio: String) async throws {
        guard let uid = almacen.idUsuario else { throw URLError(.userAuthenticationRequired) }
        let candidatas = AyudanteConsultasSupabase.variantesDeEnlace(para: idMedio)
        let expresionIn = candidatas.map { AyudanteConsultasSupabase.entrecomillarCodificadoPostgrest($0) }.joined(separator: ",")
        let filtro = expresionIn.isEmpty ? "media_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(idMedio))" : "media_id=in.(\(expresionIn))"
        let filtroPerfil = almacen.idPerfilActivo.map { "&profile_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta($0))" } ?? ""
        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/continue_watching?user_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(uid))\(filtroPerfil)&\(filtro)",
            metodo: "DELETE"
        )
        try http.asegurarExito(objeto, resp)
    }
}
