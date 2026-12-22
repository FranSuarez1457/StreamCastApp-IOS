import Foundation

/// Servicio dedicado al CRUD de la tabla `favorites` ("Mi Lista") en Supabase.
@MainActor
final class FuenteDatosFavoritosSupabase {
    private let http: ClienteHttpSupabase
    private let almacen: AlmacenSesionSupabase

    /**
     * Inicializa el servicio de favoritos con el cliente HTTP y el almacén de sesión.
     *
     * @param http Cliente HTTP ClienteHttpSupabase.
     * @param almacen Almacén local AlmacenSesionSupabase.
     */
    init(http: ClienteHttpSupabase, almacen: AlmacenSesionSupabase) {
        self.http = http
        self.almacen = almacen
    }

    /**
     * Obtiene la lista de títulos marcados como favoritos ("Mi Lista") del usuario autenticado.
     *
     * @return Arreglo de ElementoMultimedia guardados en favoritos.
     * @throws Error de red o servidor si falla la consulta.
     */
    func obtenerFavoritos() async throws -> [ElementoMultimedia] {
        guard let uid = almacen.idUsuario else { return [] }
        let filtroPerfil = almacen.idPerfilActivo.map { "&profile_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta($0))" } ?? ""
        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/favorites?user_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(uid))\(filtroPerfil)&order=added_at.desc&select=*"
        )
        try http.asegurarExito(objeto, resp)
        guard let arr = objeto as? [[String: Any]] else { return [] }
        return AyudanteConsultasSupabase.parsearElementosMultimedia(desde: arr)
    }

    /**
     * Añade o actualiza un título en la tabla favorites evitando duplicados entre variantes de enlace.
     *
     * @param elemento Película o serie ElementoMultimedia a guardar en favoritos.
     * @throws Error de red o servidor si falla la escritura.
     */
    func agregarFavorito(_ elemento: ElementoMultimedia) async throws {
        guard let uid = almacen.idUsuario else { throw URLError(.userAuthenticationRequired) }
        let valorEnlace = AyudanteConsultasSupabase.enlaceCanonico(para: elemento)
        let candidatas = AyudanteConsultasSupabase.variantesDeEnlace(para: elemento.claveRemota, esSerie: elemento.esSerie)
        let expresionIn = candidatas.map { AyudanteConsultasSupabase.entrecomillarCodificadoPostgrest($0) }.joined(separator: ",")
        let pid = almacen.idPerfilActivo
        let filtroPerfil = pid.map { "&profile_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta($0))" } ?? ""
        var carga: [String: Any] = [
            "user_id": uid,
            "title": elemento.titulo,
            "poster_url": elemento.urlPoster ?? "",
            "rating": elemento.valoracion ?? "0.0",
            "media_type": elemento.esSerie ? "serie" : "movie",
            "link": valorEnlace
        ]
        if let pid { carga["profile_id"] = pid }

        if !expresionIn.isEmpty {
            let (objPatch, respPatch) = try await http.ejecutarJSONAutenticado(
                ruta: "/rest/v1/favorites?user_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(uid))\(filtroPerfil)&link=in.(\(expresionIn))",
                metodo: "PATCH",
                cuerpo: carga,
                cabeceraPrefer: "return=representation"
            )
            if (200..<300).contains(respPatch.statusCode),
               let actualizadas = objPatch as? [[String: Any]], !actualizadas.isEmpty {
                return
            }
        }

        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/favorites",
            metodo: "POST",
            cuerpo: carga
        )
        try http.asegurarExito(objeto, resp)
    }

    /**
     * Elimina un título de favoritos coincidiendo por cualquiera de sus variantes de link y opcionalmente por título.
     *
     * @param idMedio Identificador o link del título a eliminar.
     * @param titulo Título opcional para limpiar registros guardados bajo otra clave.
     * @throws Error de red o servidor si falla la petición DELETE.
     */
    func eliminarFavorito(idMedio: String, titulo: String? = nil) async throws {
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
            ruta: "/rest/v1/favorites?user_id=eq.\(uidCod)\(filtroPerfil)&\(filtro)",
            metodo: "DELETE"
        )
        try http.asegurarExito(objeto, resp)
    }
}
