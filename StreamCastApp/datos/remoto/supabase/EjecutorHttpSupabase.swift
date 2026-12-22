import Foundation

/// Alias de compatibilidad hacia EjecutorHttpSupabase.
typealias ClienteHttpSupabase = EjecutorHttpSupabase

/// Ejecutor HTTP base para Supabase que delega la renovación JWT en GestorTokenJwt y reintenta ante HTTP 401.
@MainActor
final class EjecutorHttpSupabase {
    private let almacen: AlmacenSesion
    private let gestorJwt: GestorTokenJwt

    private let sesion: URLSession = {
        let configuracion = URLSessionConfiguration.default
        configuracion.timeoutIntervalForRequest = 20
        configuracion.timeoutIntervalForResource = 30
        configuracion.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: configuracion)
    }()

    /**
     * Crea el ejecutor HTTP base de Supabase enlazado al almacén de sesión y al gestor JWT.
     *
     * @param almacen Almacén AlmacenSesion con tokens cifrados y datos de sesión.
     * @param alRevocarSesion Callback invocado si el servidor rechaza definitivamente el refresh_token.
     */
    init(almacen: AlmacenSesion, alRevocarSesion: @escaping () -> Void) {
        self.almacen = almacen
        self.gestorJwt = GestorTokenJwt(almacen: almacen, alRevocarSesion: alRevocarSesion)
    }

    /**
     * Cancela cualquier tarea de renovación de token en curso.
     */
    func cancelarRefrescoPendiente() {
        gestorJwt.cancelarRefrescoPendiente()
    }

    /**
     * Devuelve un token JWT vigente delegando la verificación y renovación en GestorTokenJwt.
     *
     * @param forzarRefresco Si es true fuerza la renovación inmediata contra Supabase Auth.
     * @return Token JWT válido o nil si no existe sesión.
     */
    func asegurarTokenAccesoValido(forzarRefresco: Bool = false) async -> String? {
        await gestorJwt.asegurarTokenValido(forzarRefresco: forzarRefresco) { [weak self] refresco in
            guard let self else { throw URLError(.cancelled) }
            let peticion = try self.crearPeticion(
                ruta: "/auth/v1/token?grant_type=refresh_token",
                metodo: "POST",
                cuerpo: ["refresh_token": refresco],
                usarTokenUsuario: false
            )
            return try await self.ejecutarJSON(peticion)
        }
    }

    /**
     * Construye una petición HTTP URLRequest dirigida a Supabase con cabeceras API Key, autorización y cuerpo JSON.
     *
     * @param ruta Ruta relativa del endpoint de Supabase.
     * @param metodo Verbo HTTP ("GET", "POST", "PATCH" o "DELETE").
     * @param cuerpo Objeto serializable a JSON para el cuerpo (opcional).
     * @param cabeceraPrefer Valor opcional de la cabecera HTTP Prefer.
     * @param usarTokenUsuario Indica si debe adjuntarse el JWT del usuario.
     * @param tokenExplicito Token JWT explícito ya validado (opcional).
     * @return Instancia URLRequest lista para ejecutarse.
     * @throws URLError o error de serialización JSON si la URL o el cuerpo son inválidos.
     */
    func crearPeticion(
        ruta: String,
        metodo: String = "GET",
        cuerpo: Any? = nil,
        cabeceraPrefer: String? = nil,
        usarTokenUsuario: Bool = true,
        tokenExplicito: String? = nil
    ) throws -> URLRequest {
        guard let url = URL(string: "\(Constantes.urlSupabase)\(ruta)") else {
            throw URLError(.badURL)
        }
        var peticion = URLRequest(url: url)
        peticion.httpMethod = metodo
        peticion.setValue(Constantes.claveAnonSupabase, forHTTPHeaderField: "apikey")
        peticion.setValue("application/json", forHTTPHeaderField: "Content-Type")

        if usarTokenUsuario, let portador = tokenExplicito ?? almacen.tokenAcceso, !portador.isEmpty {
            peticion.setValue("Bearer \(portador)", forHTTPHeaderField: "Authorization")
        }
        if let cabeceraPrefer {
            peticion.setValue(cabeceraPrefer, forHTTPHeaderField: "Prefer")
        }
        if let cuerpo {
            peticion.httpBody = try JSONSerialization.data(withJSONObject: cuerpo)
        }
        return peticion
    }

    /**
     * Ejecuta una petición HTTP contra Supabase y deserializa la respuesta JSON junto a su HTTPURLResponse.
     *
     * @param peticion Petición URLRequest previamente configurada.
     * @return Tupla con el objeto JSON deserializado y la respuesta HTTP.
     * @throws Error de red si falla la comunicación.
     */
    func ejecutarJSON(_ peticion: URLRequest) async throws -> (Any, HTTPURLResponse) {
        let (datos, respuesta) = try await sesion.data(for: peticion)
        guard let http = respuesta as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        if datos.isEmpty { return ([:], http) }
        if let parseado = try? JSONSerialization.jsonObject(with: datos) {
            return (parseado, http)
        }
        let textoCrudo = String(data: datos, encoding: .utf8) ?? ""
        return (["message": textoCrudo], http)
    }

    /**
     * Ejecuta una petición autenticada renovando automáticamente el JWT si caducó o si Supabase responde HTTP 401.
     *
     * @param ruta Ruta relativa del endpoint PostgREST o Auth.
     * @param metodo Verbo HTTP ("GET", "POST", "PATCH" o "DELETE").
     * @param cuerpo Cuerpo JSON opcional.
     * @param cabeceraPrefer Cabecera Prefer opcional.
     * @return Tupla con el objeto JSON deserializado y el HTTPURLResponse final.
     * @throws URLError(.userAuthenticationRequired) si no hay token válido, o error de red.
     */
    func ejecutarJSONAutenticado(
        ruta: String,
        metodo: String = "GET",
        cuerpo: Any? = nil,
        cabeceraPrefer: String? = nil
    ) async throws -> (Any, HTTPURLResponse) {
        guard let token = await asegurarTokenAccesoValido(forzarRefresco: false) else {
            throw URLError(.userAuthenticationRequired)
        }

        let peticion = try crearPeticion(
            ruta: ruta,
            metodo: metodo,
            cuerpo: cuerpo,
            cabeceraPrefer: cabeceraPrefer,
            usarTokenUsuario: true,
            tokenExplicito: token
        )
        let (objeto, http) = try await ejecutarJSON(peticion)

        if http.statusCode == 401,
           let refrescado = await asegurarTokenAccesoValido(forzarRefresco: true) {
            let reintento = try crearPeticion(
                ruta: ruta,
                metodo: metodo,
                cuerpo: cuerpo,
                cabeceraPrefer: cabeceraPrefer,
                usarTokenUsuario: true,
                tokenExplicito: refrescado
            )
            return try await ejecutarJSON(reintento)
        }

        return (objeto, http)
    }

    /**
     * Verifica que la respuesta HTTP de Supabase tenga código 2xx; en caso contrario lanza un NSError descriptivo.
     *
     * @param objeto Objeto JSON devuelto por Supabase.
     * @param respuesta Respuesta HTTPURLResponse obtenida.
     * @throws NSError con el código HTTP y el mensaje devuelto por el servidor.
     */
    func asegurarExito(_ objeto: Any, _ respuesta: HTTPURLResponse) throws {
        guard (200..<300).contains(respuesta.statusCode) else {
            let dict = objeto as? [String: Any]
            let mensaje = dict?["message"] as? String ?? dict?["error_description"] as? String ?? dict?["msg"] as? String ?? "HTTP \(respuesta.statusCode)"
            print("[Supabase] Error HTTP \(respuesta.statusCode): \(mensaje)")
            throw NSError(domain: "Supabase", code: respuesta.statusCode, userInfo: [NSLocalizedDescriptionKey: mensaje])
        }
    }
}
