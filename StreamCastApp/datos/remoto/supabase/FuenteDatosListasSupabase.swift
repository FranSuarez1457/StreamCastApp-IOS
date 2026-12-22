import Foundation

/// Servicio dedicado al CRUD de listas personalizadas (`user_lists`) y sus elementos (`list_items`) en Supabase.
@MainActor
final class FuenteDatosListasSupabase {
    private let http: ClienteHttpSupabase
    private let almacen: AlmacenSesionSupabase

    /**
     * Inicializa el servicio de listas con el cliente HTTP y el almacén de sesión.
     *
     * @param http Cliente HTTP ClienteHttpSupabase.
     * @param almacen Almacén local AlmacenSesionSupabase.
     */
    init(http: ClienteHttpSupabase, almacen: AlmacenSesionSupabase) {
        self.http = http
        self.almacen = almacen
    }

    /**
     * Recupera todas las listas personalizadas del usuario autenticado junto con el número de elementos de cada una.
     *
     * @return Arreglo de RegistroListaUsuario pertenecientes al usuario.
     * @throws Error de red o servidor si falla la consulta HTTP.
     */
    func obtenerListasUsuario() async throws -> [RegistroListaUsuario] {
        guard let uid = almacen.idUsuario else { return [] }
        let uidCod = AyudanteConsultasSupabase.codificarValorConsulta(uid)
        let filtroPerfil = almacen.idPerfilActivo.map { "&profile_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta($0))" } ?? ""
        let (objConteo, respConteo) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/user_lists?user_id=eq.\(uidCod)\(filtroPerfil)&order=created_at.desc&select=*,list_items(count)"
        )
        let arr: [[String: Any]]
        if (200..<300).contains(respConteo.statusCode), let parseado = objConteo as? [[String: Any]] {
            arr = parseado
        } else {
            let (objeto, resp) = try await http.ejecutarJSONAutenticado(
                ruta: "/rest/v1/user_lists?user_id=eq.\(uidCod)\(filtroPerfil)&order=created_at.desc&select=*"
            )
            try http.asegurarExito(objeto, resp)
            guard let parseado = objeto as? [[String: Any]] else { return [] }
            arr = parseado
        }

        return arr.map { fila in
            var cantidad = (fila["item_count"] as? NSNumber)?.intValue ?? 0
            if let conteoItems = fila["list_items"] as? [[String: Any]],
               let primero = conteoItems.first,
               let c = (primero["count"] as? NSNumber)?.intValue {
                cantidad = c
            }
            return RegistroListaUsuario(
                id: AyudanteConsultasSupabase.textoNoVacio(fila["id"]) ?? UUID().uuidString,
                idUsuario: AyudanteConsultasSupabase.textoNoVacio(fila["user_id"]) ?? uid,
                nombre: AyudanteConsultasSupabase.textoNoVacio(fila["name"]) ?? "Lista",
                descripcion: fila["description"] as? String ?? "",
                esPublica: fila["is_public"] as? Bool ?? true,
                codigoCompartir: fila["share_code"] as? String ?? "",
                cantidadElementos: cantidad
            )
        }
    }

    /**
     * Crea una nueva lista personalizada pública en Supabase generando automáticamente un código compartible LST-XXXXXX.
     *
     * @param nombre Nombre visible de la nueva lista.
     * @param descripcion Descripción breve de la lista.
     * @return Registro RegistroListaUsuario creado.
     * @throws Error si no hay sesión iniciada o falla la escritura.
     */
    func crearListaUsuario(nombre: String, descripcion: String) async throws -> RegistroListaUsuario {
        guard let uid = almacen.idUsuario else { throw URLError(.userAuthenticationRequired) }
        let nombreLimpio = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        let descripcionLimpia = descripcion.trimmingCharacters(in: .whitespacesAndNewlines)
        let codigoCompartir = "LST-\(String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(6)).uppercased())"
        var cuerpo: [String: Any] = [
            "user_id": uid,
            "name": nombreLimpio,
            "description": descripcionLimpia,
            "is_public": true,
            "share_code": codigoCompartir
        ]
        if let pid = almacen.idPerfilActivo { cuerpo["profile_id"] = pid }
        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/user_lists",
            metodo: "POST",
            cuerpo: cuerpo,
            cabeceraPrefer: "return=representation"
        )
        try http.asegurarExito(objeto, resp)
        if let arr = objeto as? [[String: Any]], let fila = arr.first {
            return RegistroListaUsuario(
                id: AyudanteConsultasSupabase.textoNoVacio(fila["id"]) ?? UUID().uuidString,
                idUsuario: uid,
                nombre: AyudanteConsultasSupabase.textoNoVacio(fila["name"]) ?? nombreLimpio,
                descripcion: fila["description"] as? String ?? descripcionLimpia,
                esPublica: fila["is_public"] as? Bool ?? true,
                codigoCompartir: fila["share_code"] as? String ?? codigoCompartir,
                cantidadElementos: 0
            )
        }
        return RegistroListaUsuario(id: UUID().uuidString, idUsuario: uid, nombre: nombreLimpio, descripcion: descripcionLimpia, esPublica: true, codigoCompartir: codigoCompartir)
    }

    /**
     * Elimina permanentemente una lista personalizada perteneciente al usuario autenticado.
     *
     * @param idLista Identificador único de la lista a borrar.
     * @throws Error de red o servidor si falla la petición DELETE.
     */
    func eliminarListaUsuario(idLista: String) async throws {
        guard let uid = almacen.idUsuario else { throw URLError(.userAuthenticationRequired) }
        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/user_lists?id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(idLista))&user_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(uid))",
            metodo: "DELETE"
        )
        try http.asegurarExito(objeto, resp)
    }

    /**
     * Obtiene todos los elementos multimedia contenidos dentro de una lista personalizada.
     *
     * @param idLista Identificador de la lista en Supabase.
     * @param sesionIniciada Indica si debe consultarse con el token autenticado o de forma anónima.
     * @return Arreglo de ElementoMultimedia incluidos en la lista.
     * @throws Error de red o servidor si falla la consulta HTTP.
     */
    func obtenerElementosLista(idLista: String, sesionIniciada: Bool) async throws -> [ElementoMultimedia] {
        let ruta = "/rest/v1/list_items?list_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(idLista))&order=added_at.desc&select=*"
        let (objeto, resp): (Any, HTTPURLResponse)
        if sesionIniciada {
            (objeto, resp) = try await http.ejecutarJSONAutenticado(ruta: ruta)
        } else {
            let peticion = try http.crearPeticion(ruta: ruta, usarTokenUsuario: false)
            (objeto, resp) = try await http.ejecutarJSON(peticion)
        }
        try http.asegurarExito(objeto, resp)
        guard let arr = objeto as? [[String: Any]] else { return [] }
        return AyudanteConsultasSupabase.parsearElementosMultimedia(desde: arr)
    }

    /**
     * Añade o actualiza una película o serie dentro de la tabla list_items respetando UNIQUE(list_id, media_id).
     *
     * @param idLista Identificador de la lista destino.
     * @param elemento Elemento ElementoMultimedia a insertar.
     * @throws Error de red o servidor si falla la escritura.
     */
    func agregarMedioALista(idLista: String, elemento: ElementoMultimedia) async throws {
        let valorIdMedio = elemento.idTmdb.map(String.init) ?? elemento.claveRemota
        let candidatas = AyudanteConsultasSupabase.variantesDeEnlace(para: elemento.claveRemota, esSerie: elemento.esSerie)
        let expresionIn = candidatas.map { AyudanteConsultasSupabase.entrecomillarCodificadoPostgrest($0) }.joined(separator: ",")
        let carga: [String: Any] = [
            "list_id": idLista,
            "media_id": valorIdMedio,
            "title": elemento.titulo,
            "media_type": elemento.esSerie ? "serie" : "movie",
            "poster_url": elemento.urlPoster ?? "",
            "rating": elemento.valoracion ?? "0.0"
        ]

        if !expresionIn.isEmpty {
            let (objPatch, respPatch) = try await http.ejecutarJSONAutenticado(
                ruta: "/rest/v1/list_items?list_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(idLista))&media_id=in.(\(expresionIn))",
                metodo: "PATCH",
                cuerpo: [
                    "title": elemento.titulo,
                    "media_type": elemento.esSerie ? "serie" : "movie",
                    "poster_url": elemento.urlPoster ?? "",
                    "rating": elemento.valoracion ?? "0.0"
                ],
                cabeceraPrefer: "return=representation"
            )
            if (200..<300).contains(respPatch.statusCode),
               let actualizadas = objPatch as? [[String: Any]], !actualizadas.isEmpty {
                return
            }
        }

        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/list_items?on_conflict=list_id,media_id",
            metodo: "POST",
            cuerpo: carga,
            cabeceraPrefer: "resolution=merge-duplicates"
        )
        try http.asegurarExito(objeto, resp)
    }

    /**
     * Elimina un título concreto de una lista personalizada en Supabase cubriendo variantes de media_id.
     *
     * @param idLista Identificador de la lista origen.
     * @param idMedio Identificador del título multimedia a quitar.
     * @throws Error de red o servidor si falla la petición DELETE.
     */
    func eliminarMedioDeLista(idLista: String, idMedio: String) async throws {
        let candidatas = AyudanteConsultasSupabase.variantesDeEnlace(para: idMedio)
        let expresionIn = candidatas.map { AyudanteConsultasSupabase.entrecomillarCodificadoPostgrest($0) }.joined(separator: ",")
        let filtro = expresionIn.isEmpty ? "media_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(idMedio))" : "media_id=in.(\(expresionIn))"
        let (objeto, resp) = try await http.ejecutarJSONAutenticado(
            ruta: "/rest/v1/list_items?list_id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(idLista))&\(filtro)",
            metodo: "DELETE"
        )
        try http.asegurarExito(objeto, resp)
    }

    /**
     * Busca una lista pública compartida por otro usuario mediante su código compartible (share_code) o ID.
     *
     * @param codigoOId Código compartible (por ejemplo, "LST-1A2B3C") o identificador UUID.
     * @param sesionIniciada Indica si debe usarse token autenticado o acceso anónimo.
     * @return Registro RegistroListaUsuario encontrado o nil si no existe coincidencia.
     * @throws Error de red si falla la consulta HTTP.
     */
    func obtenerListaCompartida(codigoOId: String, sesionIniciada: Bool) async throws -> RegistroListaUsuario? {
        let limpio = codigoOId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !limpio.isEmpty else { return nil }
        let filtro = limpio.uppercased().hasPrefix("LST-")
            ? "share_code=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(limpio.uppercased()))"
            : "id=eq.\(AyudanteConsultasSupabase.codificarValorConsulta(limpio))"
        let ruta = "/rest/v1/user_lists?\(filtro)&select=*"
        let (objeto, resp): (Any, HTTPURLResponse)
        if sesionIniciada {
            (objeto, resp) = try await http.ejecutarJSONAutenticado(ruta: ruta)
        } else {
            let peticion = try http.crearPeticion(ruta: ruta, usarTokenUsuario: false)
            (objeto, resp) = try await http.ejecutarJSON(peticion)
        }
        guard (200..<300).contains(resp.statusCode),
              let arr = objeto as? [[String: Any]],
              let fila = arr.first else {
            return nil
        }
        return RegistroListaUsuario(
            id: AyudanteConsultasSupabase.textoNoVacio(fila["id"]) ?? "",
            idUsuario: AyudanteConsultasSupabase.textoNoVacio(fila["user_id"]) ?? "",
            nombre: AyudanteConsultasSupabase.textoNoVacio(fila["name"]) ?? "Lista",
            descripcion: fila["description"] as? String ?? "",
            esPublica: fila["is_public"] as? Bool ?? true,
            codigoCompartir: fila["share_code"] as? String ?? limpio,
            cantidadElementos: (fila["item_count"] as? NSNumber)?.intValue ?? 0
        )
    }
}
