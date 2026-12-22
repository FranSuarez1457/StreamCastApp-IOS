import Foundation

/// Servicio dedicado al CRUD de la tabla `watched` ("Vistos") en Supabase con respaldo de caché offline por cuenta.
@MainActor
final class FuenteDatosVistosSupabase {
    private let http: ClienteHttpSupabase
    private let almacen: AlmacenSesionSupabase

    /**
     * Inicializa el servicio de vistos con el cliente HTTP y el almacén de sesión.
     *
     * @param http Cliente HTTP ClienteHttpSupabase.
     * @param almacen Almacén local AlmacenSesionSupabase.
     */
    init(http: ClienteHttpSupabase, almacen: AlmacenSesionSupabase) {
        self.http = http
        self.almacen = almacen
    }

    /**
     * Obtiene el historial de títulos vistos desde Supabase ordenados por fecha descendente, con respaldo offline por cuenta.
     *
     * @return Arreglo de ElementoMultimedia vistos por el usuario actual.
     * @throws Error solo en casos no recuperables.
     */
    func obtenerVistos() async throws -> [ElementoMultimedia] {
        guard let uid = almacen.idUsuario else { return [] }
        let filtroPerfil = almacen.idPerfilActivo.map { "&profile_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta($0))" } ?? ""
        do {
            let (objeto, resp) = try await http.ejecutarJSONAutenticado(
                ruta: "/rest/v1/watched?user_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(uid))\(filtroPerfil)&order=created_at.desc&select=*"
            )
            try http.asegurarExito(objeto, resp)
            guard let arr = objeto as? [[String: Any]] else { return [] }
            let elementos = AyudanteConsultasSupabase.parsearElementosMultimedia(desde: arr)
            almacen.guardarVistosEnCache(elementos, uid: uid)
            return elementos
        } catch {
            print("[Supabase] Error cargando vistos remotos, usando caché local: \(error.localizedDescription)")
            return almacen.cargarVistosEnCache(uid: uid)
        }
    }

    /**
     * Registra o actualiza un título en la tabla watched respetando UNIQUE(user_id, link) y actualizando la caché local.
     *
     * @param elemento Película o serie ElementoMultimedia a marcar como vista.
     * @throws Error de red o servidor si falla la escritura en Supabase.
     */
    func agregarVisto(_ elemento: ElementoMultimedia) async throws {
        guard let uid = almacen.idUsuario else { throw URLError(.userAuthenticationRequired) }
        let valorEnlace = AyudanteConsultasSupabase.enlaceCanonico(para: elemento)
        let candidatas = AyudanteConsultasSupabase.variantesDeEnlace(para: elemento.claveRemota, esSerie: elemento.esSerie)
        let expresionIn = candidatas.map { AyudanteConsultasSupabase.entrecomillarCodificadoPostgrest($0) }.joined(separator: ",")
        let elementoNormalizado = ElementoMultimedia(
            id: elemento.idTmdb.map(String.init) ?? valorEnlace,
            titulo: elemento.titulo,
            tipo: elemento.esSerie ? "serie" : "movie",
            urlPoster: elemento.urlPoster,
            urlFondo: elemento.urlFondo ?? elemento.urlPoster,
            anio: elemento.anio,
            valoracion: elemento.valoracion ?? "0.0",
            informacion: elemento.esSerie ? "Serie" : "Película",
            sinopsis: elemento.sinopsis,
            enlace: valorEnlace,
            plataforma: elemento.plataforma ?? ""
        )

        let cargaActualizacion: [String: Any] = [
            "title": elementoNormalizado.titulo,
            "poster_url": elementoNormalizado.urlPoster ?? "",
            "rating": elementoNormalizado.valoracion ?? "0.0",
            "media_type": elementoNormalizado.esSerie ? "serie" : "movie",
            "platform": elementoNormalizado.plataforma ?? ""
        ]

        let pid = almacen.idPerfilActivo
        let filtroPerfil = pid.map { "&profile_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta($0))" } ?? ""

        if !expresionIn.isEmpty {
            let (objPatch, respPatch) = try await http.ejecutarJSONAutenticado(
                ruta: "/rest/v1/watched?user_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(uid))\(filtroPerfil)&link=in.(\(expresionIn))",
                metodo: "PATCH",
                cuerpo: cargaActualizacion,
                cabeceraPrefer: "return=representation"
            )
            if (200..<300).contains(respPatch.statusCode),
               let actualizadas = objPatch as? [[String: Any]], !actualizadas.isEmpty {
                agregarVistoACache(elementoNormalizado, uid: uid)
                return
            }
        }

        var cargaInsercion = cargaActualizacion
        cargaInsercion["user_id"] = uid
        cargaInsercion["link"] = valorEnlace
        if let pid { cargaInsercion["profile_id"] = pid }

        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/watched",
            metodo: "POST",
            cuerpo: cargaInsercion,
            cabeceraPrefer: "resolution=merge-duplicates"
        )
        try http.asegurarExito(objeto, resp)
        agregarVistoACache(elementoNormalizado, uid: uid)
    }

    /**
     * Quita un título del historial de vistos en Supabase (cubriendo variantes numéricas y `tmdb://`) y en caché local.
     *
     * @param idMedio Identificador o link del contenido a eliminar.
     * @param titulo Título opcional para coincidencia adicional.
     * @throws Error de red o servidor si falla la petición DELETE.
     */
    func eliminarVisto(idMedio: String, titulo: String? = nil) async throws {
        guard let uid = almacen.idUsuario else { throw URLError(.userAuthenticationRequired) }
        let uidCod = AyudanteConsultasSupabase.codificarValorConsulta(uid)
        let candidatas = AyudanteConsultasSupabase.variantesDeEnlace(para: idMedio)
        let expresionIn = candidatas.map { AyudanteConsultasSupabase.entrecomillarCodificadoPostgrest($0) }.joined(separator: ",")
        let filtro: String
        if let titulo, !titulo.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let tituloComillas = AyudanteConsultasSupabase.entrecomillarCodificadoPostgrest(titulo)
            filtro = !expresionIn.isEmpty
                ? "or=(link.in.(\(expresionIn)),title.eq.\(tituloComillas))"
                : "title=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(titulo))"
        } else {
            filtro = "link=in.(\(expresionIn))"
        }

        let filtroPerfil = almacen.idPerfilActivo.map { "&profile_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta($0))" } ?? ""
        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/watched?user_id=eq.\(uidCod)\(filtroPerfil)&\(filtro)",
            metodo: "DELETE"
        )
        try http.asegurarExito(objeto, resp)
        quitarVistoDeCache(idMedio: idMedio, titulo: titulo, uid: uid)
    }

    func obtenerEpisodiosVistos(idTmdbSerie: String) async -> Set<String> {
        let locales = almacen.cargarEpisodiosVistosEnCache(claveSerie: idTmdbSerie)
        guard let uid = almacen.idUsuario else { return locales }
        let uidCod = AyudanteConsultasSupabase.codificarValorConsulta(uid)
        let tmdbCod = AyudanteConsultasSupabase.codificarValorConsulta(idTmdbSerie)
        let filtroPerfil = almacen.idPerfilActivo.map { "&profile_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta($0))" } ?? ""
        do {
            let (objeto, resp) = try await http.ejecutarJSONAutenticado(
                ruta: "/rest/v1/watched_episodes?user_id=eq.\(uidCod)\(filtroPerfil)&tmdb_id=eq.\(tmdbCod)&select=season,episode"
            )
            try http.asegurarExito(objeto, resp)
            guard let arr = objeto as? [[String: Any]] else { return locales }
            var combinados = locales
            for fila in arr {
                let s = (fila["season"] as? NSNumber)?.intValue ?? 0
                let e = (fila["episode"] as? NSNumber)?.intValue ?? 0
                if s > 0 && e > 0 { combinados.insert("S\(s)E\(e)") }
            }
            almacen.guardarEpisodiosVistosEnCache(combinados, claveSerie: idTmdbSerie)
            return combinados
        } catch {
            return locales
        }
    }

    func marcarEpisodioVisto(idTmdbSerie: String, temporada: Int, episodio: Int, visto: Bool) async {
        var conjunto = almacen.cargarEpisodiosVistosEnCache(claveSerie: idTmdbSerie)
        let clave = "S\(temporada)E\(episodio)"
        if visto { conjunto.insert(clave) } else { conjunto.remove(clave) }
        almacen.guardarEpisodiosVistosEnCache(conjunto, claveSerie: idTmdbSerie)

        guard let uid = almacen.idUsuario else { return }
        let pid = almacen.idPerfilActivo
        let uidCod = AyudanteConsultasSupabase.codificarValorConsulta(uid)
        let tmdbCod = AyudanteConsultasSupabase.codificarValorConsulta(idTmdbSerie)
        let filtroPerfil = pid.map { "&profile_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta($0))" } ?? ""

        if visto {
            var cuerpo: [String: Any] = [
                "user_id": uid,
                "tmdb_id": idTmdbSerie,
                "season": temporada,
                "episode": episodio
            ]
            if let pid { cuerpo["profile_id"] = pid }
            _ = try? await http.ejecutarJSONAutenticado(
                ruta: "/rest/v1/watched_episodes?on_conflict=user_id,profile_id,tmdb_id,season,episode",
                metodo: "POST",
                cuerpo: cuerpo,
                cabeceraPrefer: "resolution=merge-duplicates"
            )
        } else {
            _ = try? await http.ejecutarJSONAutenticado(
                ruta: "/rest/v1/watched_episodes?user_id=eq.\(uidCod)\(filtroPerfil)&tmdb_id=eq.\(tmdbCod)&season=eq.\(temporada)&episode=eq.\(episodio)",
                metodo: "DELETE"
            )
        }
    }

    /**
     * Inserta un elemento al principio de la caché local de vistos de la cuenta evitando duplicados.
     *
     * @param elemento Elemento ElementoMultimedia recién marcado como visto.
     * @param uid Identificador del usuario propietario de la caché.
     */
    private func agregarVistoACache(_ elemento: ElementoMultimedia, uid: String) {
        var enCache = almacen.cargarVistosEnCache(uid: uid)
        enCache.removeAll { $0.coincideCon(elemento) }
        enCache.insert(elemento, at: 0)
        almacen.guardarVistosEnCache(enCache, uid: uid)
    }

    /**
     * Retira un título de la caché local de vistos tras eliminarlo en Supabase.
     *
     * @param idMedio Identificador o link del contenido eliminado.
     * @param titulo Título opcional para coincidencia adicional.
     * @param uid Identificador del usuario propietario de la caché.
     */
    private func quitarVistoDeCache(idMedio: String, titulo: String?, uid: String) {
        let conjuntoCandidatas = Set(AyudanteConsultasSupabase.variantesDeEnlace(para: idMedio))
        let tmdbObjetivo = ElementoMultimedia.extraerIdTmdb(desde: idMedio)
        var enCache = almacen.cargarVistosEnCache(uid: uid)
        enCache.removeAll { item in
            conjuntoCandidatas.contains(item.id) ||
            (item.enlace != nil && conjuntoCandidatas.contains(item.enlace!)) ||
            conjuntoCandidatas.contains(item.claveRemota) ||
            (tmdbObjetivo != nil && item.idTmdb == tmdbObjetivo) ||
            (titulo != nil && !titulo!.isEmpty && item.titulo.caseInsensitiveCompare(titulo!) == .orderedSame)
        }
        almacen.guardarVistosEnCache(enCache, uid: uid)
    }
}
