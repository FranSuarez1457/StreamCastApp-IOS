import Foundation

struct ContinueWatchingRecord: Identifiable, Codable, Hashable {
    var id: Int64 = 0
    var mediaId: String
    var title: String
    var posterUrl: String
    var videoUrl: String
    var mediaType: String
    var currentPositionMs: Int64
    var durationMs: Int64
    var currentMinute: Int
    var season: Int?
    var episode: Int?
    var lastWatchedTimestamp: Int64
}

struct UserListRecord: Identifiable, Codable, Hashable {
    var id: String
    var userId: String
    var name: String
    var description: String
    var isPublic: Bool
    var shareCode: String
    var itemCount: Int = 0
}

struct CustomStreamRecord: Identifiable, Codable, Hashable {
    var id: Int64
    var imdbId: String
    var tmdbId: Int?
    var mediaType: String
    var season: Int?
    var episode: Int?
    var title: String
    var streamUrl: String
    var serverName: String
    var quality: String
    var language: String
    var active: Bool
}

@MainActor
final class SupabaseClient: ObservableObject {
    static let shared = SupabaseClient()

    @Published private(set) var isLoggedIn: Bool = false
    @Published private(set) var currentUser: UserProfile? = nil
    @Published var realDebridKey: String? = nil

    private let defaults = UserDefaults.standard
    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 30
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }()

    /// Tarea compartida de refresco de token para evitar colisiones de rotación de refresh_token entre llamadas paralelas.
    private var activeRefreshTask: Task<String?, Never>? = nil

    private enum Keys {
        static let accessToken = "sb_access_token"
        static let refreshToken = "sb_refresh_token"
        static let expiresAt = "sb_expires_at"
        static let userId = "sb_user_id"
        static let userEmail = "sb_user_email"
        static let userName = "sb_user_name"
        static let userUsername = "sb_user_username"
        static let realDebrid = "sb_real_debrid_key"
        static let cachedWatchedPrefix = "sb_cached_watched_"
    }

    /**
     * Inicializa el cliente singleton de Supabase restaurando cualquier sesión guardada previamente en local.
     */
    private init() {
        loadLocalSession()
    }

    /**
     * Carga el token de acceso, datos del perfil y clave Real-Debrid almacenados en UserDefaults.
     */
    private func loadLocalSession() {
        let token = defaults.string(forKey: Keys.accessToken)
        let uid = defaults.string(forKey: Keys.userId)
        if let token, !token.isEmpty, let uid, !uid.isEmpty {
            isLoggedIn = true
            currentUser = UserProfile(
                id: uid,
                name: defaults.string(forKey: Keys.userName),
                username: defaults.string(forKey: Keys.userUsername),
                email: defaults.string(forKey: Keys.userEmail)
            )
            realDebridKey = defaults.string(forKey: Keys.realDebrid)
        } else {
            isLoggedIn = false
            currentUser = nil
        }
    }

    var accessToken: String? { defaults.string(forKey: Keys.accessToken) }
    var refreshToken: String? { defaults.string(forKey: Keys.refreshToken) }
    var userId: String? { defaults.string(forKey: Keys.userId) }

    /**
     * Cierra la sesión activa eliminando tokens, perfil, clave Real-Debrid y reseteando el estado en memoria de todas las pantallas.
     */
    func logout() {
        activeRefreshTask?.cancel()
        activeRefreshTask = nil
        [
            Keys.accessToken, Keys.refreshToken, Keys.expiresAt,
            Keys.userId, Keys.userEmail, Keys.userName, Keys.userUsername, Keys.realDebrid
        ].forEach {
            defaults.removeObject(forKey: $0)
        }
        isLoggedIn = false
        currentUser = nil
        realDebridKey = nil
        HomeState.shared.resetForAccountChange()
        ProfileState.shared.resetForAccountChange()
    }

    // MARK: - Gestión de JWT y Renovación Automática (HTTP 401)
    /**
     * Decodifica el claim `exp` (segundos Unix) de un token JWT de Supabase para detectar caducidad antes de enviar la petición.
     *
     * @param jwt Cadena JWT en formato header.payload.signature.
     * @return Marca temporal Unix en segundos de expiración, o nil si no puede decodificarse.
     */
    private func extractJwtExpiration(_ jwt: String) -> TimeInterval? {
        let segments = jwt.split(separator: ".")
        guard segments.count >= 2 else { return nil }
        var base64 = String(segments[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = base64.count % 4
        if remainder > 0 {
            base64 += String(repeating: "=", count: 4 - remainder)
        }
        guard let data = Data(base64Encoded: base64),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let exp = json["exp"] as? TimeInterval else {
            return nil
        }
        return exp
    }

    /**
     * Devuelve un access_token JWT vigente, renovándolo automáticamente con refresh_token si falta menos de 60 segundos para caducar.
     *
     * @param forceRefresh Si es true fuerza la renovación con Supabase Auth aunque el token local no parezca caducado.
     * @return Token JWT válido o nil si no hay sesión o no se pudo renovar.
     */
    func ensureValidAccessToken(forceRefresh: Bool = false) async -> String? {
        guard let uid = userId, !uid.isEmpty else { return nil }
        let currentToken = accessToken

        if !forceRefresh, let token = currentToken, !token.isEmpty {
            var exp = defaults.double(forKey: Keys.expiresAt)
            if exp <= 0, let decodedExp = extractJwtExpiration(token) {
                exp = decodedExp
                defaults.set(decodedExp, forKey: Keys.expiresAt)
            }
            let now = Date().timeIntervalSince1970
            if exp <= 0 || exp > now + 60 {
                return token
            }
        }

        return await refreshSessionToken()
    }

    /**
     * Renueva la sesión de usuario en Supabase Auth mediante `grant_type=refresh_token` deduplicando peticiones concurrentes.
     *
     * @return Nuevo access_token JWT si la renovación tuvo éxito, o nil si falló.
     */
    private func refreshSessionToken() async -> String? {
        if let existing = activeRefreshTask {
            return await existing.value
        }

        let task = Task<String?, Never> { [weak self] in
            guard let self else { return nil }
            guard let storedRefresh = self.refreshToken, !storedRefresh.isEmpty else {
                return nil
            }

            do {
                let req = try self.makeRequest(
                    path: "/auth/v1/token?grant_type=refresh_token",
                    method: "POST",
                    body: ["refresh_token": storedRefresh],
                    useUserToken: false
                )
                let (obj, http) = try await self.executeJSON(req)

                if (200..<300).contains(http.statusCode),
                   let dict = obj as? [String: Any],
                   let newAccess = dict["access_token"] as? String,
                   !newAccess.isEmpty {
                    let newRefresh = (dict["refresh_token"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? storedRefresh
                    let expiresIn = (dict["expires_in"] as? NSNumber)?.doubleValue ?? 3600
                    let newExpiresAt = Date().timeIntervalSince1970 + expiresIn

                    self.defaults.set(newAccess, forKey: Keys.accessToken)
                    self.defaults.set(newRefresh, forKey: Keys.refreshToken)
                    self.defaults.set(newExpiresAt, forKey: Keys.expiresAt)
                    return newAccess
                }

                // Si Supabase rechaza el refresh_token (400/401), la sesión ha expirado definitivamente
                if http.statusCode == 400 || http.statusCode == 401 {
                    print("[Supabase] Refresh token rechazado (HTTP \(http.statusCode)); cerrando sesión para re-autenticar.")
                    self.logout()
                }
            } catch {
                // Error de red temporal: conservar sesión local para modo offline
                print("[Supabase] Error de red al renovar token: \(error.localizedDescription)")
            }
            return nil
        }

        activeRefreshTask = task
        let result = await task.value
        activeRefreshTask = nil
        return result
    }

    // MARK: - Helpers HTTP
    /**
     * Construye una petición HTTP URLRequest dirigida a Supabase con cabeceras de API Key, autorización y cuerpo JSON.
     *
     * @param path Ruta relativa del endpoint de Supabase (Auth o PostgREST).
     * @param method Verbo HTTP ("GET", "POST", "PATCH" o "DELETE").
     * @param body Objeto serializable a JSON para el cuerpo de la petición (opcional).
     * @param prefer Valor opcional de la cabecera HTTP Prefer (por ejemplo, "resolution=merge-duplicates").
     * @param useUserToken Indica si debe autenticarse con el JWT del usuario (true) o de forma anónima (false).
     * @param tokenOverride Token JWT explícito ya validado para esta petición (opcional).
     * @return Instancia URLRequest lista para ejecutarse.
     * @throws URLError o error de serialización JSON si la URL o el cuerpo son inválidos.
     */
    private func makeRequest(
        path: String,
        method: String = "GET",
        body: Any? = nil,
        prefer: String? = nil,
        useUserToken: Bool = true,
        tokenOverride: String? = nil
    ) throws -> URLRequest {
        guard let url = URL(string: "\(Constants.supabaseURL)\(path)") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(Constants.supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        if useUserToken {
            let bearer = tokenOverride ?? accessToken
            if let bearer, !bearer.isEmpty {
                request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")
            }
        }

        if let prefer {
            request.setValue(prefer, forHTTPHeaderField: "Prefer")
        }
        if let body {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        return request
    }

    /**
     * Ejecuta una petición HTTP contra Supabase y deserializa la respuesta JSON junto a su HTTPURLResponse.
     *
     * @param request Petición URLRequest previamente configurada.
     * @return Tupla con el objeto JSON parseado (o diccionario vacío si no hay cuerpo) y la respuesta HTTP.
     * @throws Error de red o de parseo JSON si falla la comunicación.
     */
    private func executeJSON(_ request: URLRequest) async throws -> (Any, HTTPURLResponse) {
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw URLError(.badServerResponse)
        }
        if data.isEmpty {
            return ([:], http)
        }
        if let parsed = try? JSONSerialization.jsonObject(with: data) {
            return (parsed, http)
        }
        let rawText = String(data: data, encoding: .utf8) ?? ""
        return (["message": rawText], http)
    }

    /**
     * Ejecuta una petición autenticada contra Supabase renovando automáticamente el JWT si caducó o si el servidor responde HTTP 401.
     *
     * @param path Ruta relativa del endpoint PostgREST o Auth.
     * @param method Verbo HTTP ("GET", "POST", "PATCH" o "DELETE").
     * @param body Cuerpo JSON opcional.
     * @param prefer Cabecera Prefer opcional.
     * @return Tupla con el objeto JSON deserializado y el HTTPURLResponse final.
     * @throws URLError(.userAuthenticationRequired) si no existe token válido, o error de red.
     */
    private func executeAuthenticatedJSON(
        path: String,
        method: String = "GET",
        body: Any? = nil,
        prefer: String? = nil
    ) async throws -> (Any, HTTPURLResponse) {
        guard let token = await ensureValidAccessToken(forceRefresh: false) else {
            throw URLError(.userAuthenticationRequired)
        }

        let req = try makeRequest(
            path: path,
            method: method,
            body: body,
            prefer: prefer,
            useUserToken: true,
            tokenOverride: token
        )
        let (obj, http) = try await executeJSON(req)

        if http.statusCode == 401 {
            if let refreshed = await ensureValidAccessToken(forceRefresh: true) {
                let retryReq = try makeRequest(
                    path: path,
                    method: method,
                    body: body,
                    prefer: prefer,
                    useUserToken: true,
                    tokenOverride: refreshed
                )
                return try await executeJSON(retryReq)
            }
        }

        return (obj, http)
    }

    /**
     * Verifica que una respuesta HTTP de Supabase tenga código 2xx; en caso contrario lanza un NSError descriptivo.
     *
     * @param obj Objeto JSON devuelto por Supabase.
     * @param http Respuesta HTTPURLResponse obtenida.
     * @throws NSError con el código HTTP y el mensaje devuelto por PostgREST/Auth.
     */
    private func ensureSuccess(_ obj: Any, _ http: HTTPURLResponse) throws {
        guard (200..<300).contains(http.statusCode) else {
            let dict = obj as? [String: Any]
            let msg = dict?["message"] as? String ?? dict?["error_description"] as? String ?? dict?["msg"] as? String ?? "HTTP \(http.statusCode)"
            print("[Supabase] Error HTTP \(http.statusCode): \(msg)")
            throw NSError(domain: "Supabase", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }
    }

    /**
     * Codifica un valor de filtro para consultas PostgREST escapando caracteres reservados de URL y operadores.
     *
     * @param value Cadena sin codificar (por ejemplo, UUID, media_id, enlace o título).
     * @return Cadena segura con percent-encoding UTF-8.
     */
    private func encodeQueryValue(_ value: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+#/?,()")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    /**
     * Envuelve y escapa un valor entre comillas dobles para operadores PostgREST `in.(...)` y `or=(...)`,
     * evitando errores HTTP 400 cuando contiene `:` (`tmdb://movie/...`, `Spider-Man: ...`), `,`, `/` o paréntesis.
     *
     * @param value Cadena original a entrecomillar.
     * @return Cadena escapada y codificada para insertarse en la URL de PostgREST.
     */
    private func postgrestQuotedEncoded(_ value: String) -> String {
        let escaped = value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return encodeQueryValue("\"\(escaped)\"")
    }

    /**
     * Genera todas las variantes de clave válidas en Supabase para un mismo título (ID numérico y URIs `tmdb://...`)
     * garantizando compatibilidad total entre filas antiguas y el formato actual de Android/iOS.
     *
     * @param rawId Identificador o enlace recibido (por ejemplo, "81188" o "tmdb://movie/81188").
     * @param isSeries Tipo opcional para restringir la URI a película o serie (nil incluye ambas variantes).
     * @return Lista sin duplicados de claves candidatas.
     */
    private func linkCandidates(for rawId: String, isSeries: Bool? = nil) -> [String] {
        var candidates: [String] = []
        let trimmed = rawId.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            candidates.append(trimmed)
        }
        if let tid = MediaItem.extractTmdbId(from: trimmed) {
            let bare = "\(tid)"
            if !candidates.contains(bare) { candidates.append(bare) }
            if isSeries != true {
                let movieUri = "tmdb://movie/\(tid)"
                if !candidates.contains(movieUri) { candidates.append(movieUri) }
            }
            if isSeries != false {
                for uri in ["tmdb://tv/\(tid)", "tmdb://serie/\(tid)", "tmdb://series/\(tid)"] where !candidates.contains(uri) {
                    candidates.append(uri)
                }
            }
        }
        return candidates
    }

    /**
     * Construye el valor canónico de `link` para nuevas inserciones en `watched` y `favorites`,
     * respetando el formato URI `tmdb://movie/<id>` / `tmdb://tv/<id>` compatible con la restricción UNIQUE (user_id, link).
     *
     * @param item Elemento MediaItem a persistir.
     * @return Cadena `link` normalizada y no vacía.
     */
    private func canonicalWatchedLink(for item: MediaItem) -> String {
        if let existingLink = item.link?.trimmingCharacters(in: .whitespacesAndNewlines),
           existingLink.lowercased().hasPrefix("tmdb://") {
            return existingLink
        }
        if let tid = item.tmdbId {
            return item.isSeries ? "tmdb://tv/\(tid)" : "tmdb://movie/\(tid)"
        }
        return item.remoteKey
    }

    /**
     * Extrae una representación de texto no vacía a partir de un valor JSON que puede ser String o NSNumber.
     *
     * @param value Valor crudo proveniente de un diccionario JSON deserializado.
     * @return Cadena recortada si tiene contenido, o nil en caso contrario.
     */
    private func nonEmptyString(_ value: Any?) -> String? {
        if let str = value as? String {
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let num = value as? NSNumber {
            return num.stringValue
        }
        return nil
    }

    /**
     * Transforma un arreglo de filas PostgREST (favorites, watched o list_items) en MediaItem deduplicados y con IDs seguros.
     * Nunca usa el PK numérico interno `id` de Supabase como ID de TMDB para evitar abrir películas distintas al pulsar.
     *
     * @param rows Filas JSON devueltas por Supabase.
     * @return Arreglo limpio y deduplicado de MediaItem.
     */
    private func parseMediaItems(from rows: [[String: Any]]) -> [MediaItem] {
        var result: [MediaItem] = []
        var seen = Set<String>()

        for (index, row) in rows.enumerated() {
            let mediaIdVal = nonEmptyString(row["media_id"])
            let linkVal = nonEmptyString(row["link"])
            let titleVal = nonEmptyString(row["title"]) ?? "Contenido"
            let rawType = nonEmptyString(row["media_type"]) ?? "movie"
            let inferredFromLink: String? = {
                let lowerLink = (linkVal ?? mediaIdVal ?? "").lowercased()
                if lowerLink.hasPrefix("tmdb://tv/") || lowerLink.hasPrefix("tmdb://serie") {
                    return "serie"
                }
                return nil
            }()
            let normalizedType = MediaItem.normalizeMediaType(inferredFromLink ?? rawType)
            let posterVal = MediaItem.normalizePosterUrl(nonEmptyString(row["poster_url"]))
            let ratingVal = nonEmptyString(row["rating"])
            let rawPlatform = nonEmptyString(row["platform"])
            let platformVal = (rawPlatform?.uppercased() == "EMPTY") ? nil : rawPlatform

            // Priorizar media_id o link; si ninguno existe, usar identificador sintético no numérico para que nunca choque con un TMDB ID
            let resolvedId: String
            if let mediaIdVal {
                resolvedId = mediaIdVal
            } else if let linkVal {
                resolvedId = linkVal
            } else if let pk = nonEmptyString(row["id"]) {
                resolvedId = "row_\(pk)"
            } else {
                resolvedId = "title:\(titleVal)_\(index)"
            }

            let item = MediaItem(
                id: resolvedId,
                title: titleVal,
                type: normalizedType,
                posterUrl: posterVal,
                backdropUrl: posterVal,
                rating: ratingVal,
                info: normalizedType == "serie" ? "Serie" : "Película",
                link: linkVal ?? mediaIdVal,
                platform: platformVal
            )

            if seen.insert(item.uniqueIdentityKey).inserted {
                result.append(item)
            }
        }
        return result
    }

    // MARK: - Auth
    /**
     * Inicia sesión de usuario en Supabase Auth mediante correo y contraseña, limpia cachés de cuentas previas y persiste la sesión.
     *
     * @param email Correo electrónico de la cuenta.
     * @param password Contraseña del usuario.
     * @return Perfil UserProfile del usuario autenticado.
     * @throws NSError si las credenciales son incorrectas o falla la comunicación con Supabase Auth.
     */
    func signIn(email: String, password: String) async throws -> UserProfile {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let req = try makeRequest(
            path: "/auth/v1/token?grant_type=password",
            method: "POST",
            body: ["email": cleanEmail, "password": password],
            useUserToken: false
        )
        let (obj, http) = try await executeJSON(req)
        guard let dict = obj as? [String: Any] else { throw URLError(.cannotParseResponse) }
        guard (200..<300).contains(http.statusCode) else {
            let msg = (dict["error_description"] as? String) ?? (dict["msg"] as? String) ?? "Credenciales incorrectas"
            throw NSError(domain: "SupabaseAuth", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }

        let access = dict["access_token"] as? String ?? ""
        let refresh = dict["refresh_token"] as? String ?? ""
        let expiresIn = (dict["expires_in"] as? NSNumber)?.doubleValue ?? 3600
        let expiresAt = Date().timeIntervalSince1970 + expiresIn
        let userDict = dict["user"] as? [String: Any] ?? [:]
        let uid = userDict["id"] as? String ?? ""
        let meta = userDict["user_metadata"] as? [String: Any] ?? [:]
        let fullName = meta["full_name"] as? String ?? meta["name"] as? String ?? cleanEmail
        let username = meta["username"] as? String ?? cleanEmail.components(separatedBy: "@").first ?? "usuario"

        // Limpiar el estado en memoria de cualquier cuenta anterior
        HomeState.shared.resetForAccountChange()
        ProfileState.shared.resetForAccountChange()

        defaults.set(access, forKey: Keys.accessToken)
        defaults.set(refresh, forKey: Keys.refreshToken)
        defaults.set(expiresAt, forKey: Keys.expiresAt)
        defaults.set(uid, forKey: Keys.userId)
        defaults.set(cleanEmail, forKey: Keys.userEmail)
        defaults.set(fullName, forKey: Keys.userName)
        defaults.set(username, forKey: Keys.userUsername)
        defaults.removeObject(forKey: Keys.realDebrid)
        self.realDebridKey = nil

        let profile = UserProfile(id: uid, name: fullName, username: username, email: cleanEmail)
        self.currentUser = profile
        self.isLoggedIn = true

        await refreshUserProfile()
        return self.currentUser ?? profile
    }

    /**
     * Registra un nuevo usuario en Supabase Auth comprobando primero que el username no esté ocupado y creando su perfil en la tabla profiles.
     *
     * @param email Correo electrónico de registro.
     * @param password Contraseña elegida.
     * @param fullName Nombre completo del usuario.
     * @param username Nombre de usuario único (se normaliza a minúsculas).
     * @return Perfil UserProfile recién creado y autenticado.
     * @throws NSError (código 409) si el username ya existe o si falla el registro en Supabase.
     */
    func signUp(email: String, password: String, fullName: String, username: String) async throws -> UserProfile {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanUser = username.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        // Verificar unicidad de username
        let checkReq = try makeRequest(
            path: "/rest/v1/profiles?username=eq.\(encodeQueryValue(cleanUser))&select=id",
            method: "GET",
            useUserToken: false
        )
        if let (arrObj, _) = try? await executeJSON(checkReq),
           let arr = arrObj as? [[String: Any]], !arr.isEmpty {
            throw NSError(domain: "SupabaseAuth", code: 409, userInfo: [NSLocalizedDescriptionKey: "El nombre de usuario ya está en uso."])
        }

        let req = try makeRequest(
            path: "/auth/v1/signup",
            method: "POST",
            body: [
                "email": cleanEmail,
                "password": password,
                "data": [
                    "name": fullName,
                    "full_name": fullName,
                    "username": cleanUser
                ]
            ],
            useUserToken: false
        )
        let (obj, http) = try await executeJSON(req)
        guard let dict = obj as? [String: Any] else { throw URLError(.cannotParseResponse) }
        guard (200..<300).contains(http.statusCode) else {
            let msg = (dict["error_description"] as? String) ?? (dict["msg"] as? String) ?? "No se pudo completar el registro"
            throw NSError(domain: "SupabaseAuth", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
        }

        if let access = dict["access_token"] as? String, !access.isEmpty,
           let userDict = dict["user"] as? [String: Any],
           let uid = userDict["id"] as? String {
            let expiresIn = (dict["expires_in"] as? NSNumber)?.doubleValue ?? 3600
            let expiresAt = Date().timeIntervalSince1970 + expiresIn

            HomeState.shared.resetForAccountChange()
            ProfileState.shared.resetForAccountChange()

            defaults.set(access, forKey: Keys.accessToken)
            defaults.set(dict["refresh_token"] as? String ?? "", forKey: Keys.refreshToken)
            defaults.set(expiresAt, forKey: Keys.expiresAt)
            defaults.set(uid, forKey: Keys.userId)
            defaults.set(cleanEmail, forKey: Keys.userEmail)
            defaults.set(fullName, forKey: Keys.userName)
            defaults.set(cleanUser, forKey: Keys.userUsername)
            defaults.removeObject(forKey: Keys.realDebrid)
            self.realDebridKey = nil

            _ = try? await executeAuthenticatedJSON(
                path: "/rest/v1/profiles",
                method: "POST",
                body: [
                    "id": uid,
                    "username": cleanUser,
                    "name": fullName,
                    "email": cleanEmail
                ],
                prefer: "resolution=merge-duplicates"
            )

            let profile = UserProfile(id: uid, name: fullName, username: cleanUser, email: cleanEmail)
            self.currentUser = profile
            self.isLoggedIn = true
            return profile
        }

        return try await signIn(email: cleanEmail, password: password)
    }

    /**
     * Sincroniza desde la tabla profiles el nombre, username, email y API Key de Real-Debrid del usuario autenticado.
     */
    func refreshUserProfile() async {
        guard let uid = userId, !uid.isEmpty else { return }
        do {
            let (obj, http) = try await executeAuthenticatedJSON(
                path: "/rest/v1/profiles?id=eq.\(encodeQueryValue(uid))&select=id,name,username,email,real_debrid_key"
            )
            guard (200..<300).contains(http.statusCode),
                  let arr = obj as? [[String: Any]],
                  let row = arr.first else { return }

            let name = nonEmptyString(row["name"]) ?? currentUser?.name
            let username = nonEmptyString(row["username"]) ?? currentUser?.username
            let email = nonEmptyString(row["email"]) ?? currentUser?.email
            let rdKey = (row["real_debrid_key"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

            if let name { defaults.set(name, forKey: Keys.userName) }
            if let username { defaults.set(username, forKey: Keys.userUsername) }
            if let email { defaults.set(email, forKey: Keys.userEmail) }
            defaults.set(rdKey, forKey: Keys.realDebrid)

            self.currentUser = UserProfile(id: uid, name: name, username: username, email: email)
            self.realDebridKey = rdKey.isEmpty ? nil : rdKey
        } catch {
            print("[Supabase] Error sincronizando perfil: \(error.localizedDescription)")
        }
    }

    // MARK: - Real-Debrid Key
    /**
     * Descarga desde la tabla profiles de Supabase la API Key de Real-Debrid del usuario y la sincroniza en local.
     *
     * @return Clave de Real-Debrid limpia o nil si no está configurada.
     * @throws Error de red si falla la consulta HTTP.
     */
    @discardableResult
    func fetchRealDebridKey() async throws -> String? {
        guard let uid = userId else { return nil }
        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/profiles?id=eq.\(encodeQueryValue(uid))&select=real_debrid_key"
        )
        try ensureSuccess(obj, http)
        guard let arr = obj as? [[String: Any]] else { return realDebridKey }
        let rawKey = (arr.first?["real_debrid_key"] as? String) ?? ""
        let clean = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        defaults.set(clean, forKey: Keys.realDebrid)
        self.realDebridKey = clean.isEmpty ? nil : clean
        return self.realDebridKey
    }

    /**
     * Actualiza la API Key de Real-Debrid del usuario en la tabla profiles de Supabase y en UserDefaults.
     *
     * @param key Token API de Real-Debrid introducido por el usuario.
     * @throws Error si Supabase responde con un código HTTP de error.
     */
    func saveRealDebridKey(_ key: String) async throws {
        guard let uid = userId else { throw URLError(.userAuthenticationRequired) }
        let clean = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/profiles?id=eq.\(encodeQueryValue(uid))",
            method: "PATCH",
            body: ["real_debrid_key": clean]
        )
        try ensureSuccess(obj, http)
        defaults.set(clean, forKey: Keys.realDebrid)
        self.realDebridKey = clean.isEmpty ? nil : clean
    }

    // MARK: - Favoritos
    /**
     * Obtiene la lista de títulos marcados como favoritos ("Mi Lista") del usuario autenticado desde Supabase.
     *
     * @return Arreglo de MediaItem guardados en favoritos.
     * @throws Error de red o de servidor si falla la consulta a Supabase.
     */
    func getFavorites() async throws -> [MediaItem] {
        guard let uid = userId else { return [] }
        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/favorites?user_id=eq.\(encodeQueryValue(uid))&order=added_at.desc&select=*"
        )
        try ensureSuccess(obj, http)
        guard let arr = obj as? [[String: Any]] else { return [] }
        return parseMediaItems(from: arr)
    }

    /**
     * Añade o actualiza un título en la tabla favorites de Supabase evitando duplicados y respetando el esquema real.
     *
     * @param item Película o serie MediaItem a añadir a favoritos.
     * @throws Error de red o de servidor si falla el guardado en Supabase.
     */
    func addFavorite(_ item: MediaItem) async throws {
        guard let uid = userId else { throw URLError(.userAuthenticationRequired) }
        let linkVal = canonicalWatchedLink(for: item)
        let candidates = linkCandidates(for: item.remoteKey, isSeries: item.isSeries)
        let inExpr = candidates.map { postgrestQuotedEncoded($0) }.joined(separator: ",")
        let payload: [String: Any] = [
            "user_id": uid,
            "title": item.title,
            "poster_url": item.posterUrl ?? "",
            "rating": item.rating ?? "0.0",
            "media_type": item.isSeries ? "serie" : "movie",
            "link": linkVal
        ]

        // Intentar actualizar si ya existe la fila con cualquier formato de link (favorites no tiene UNIQUE en user_id,link)
        if !inExpr.isEmpty {
            let (patchObj, patchHttp) = try await executeAuthenticatedJSON(
                path: "/rest/v1/favorites?user_id=eq.\(encodeQueryValue(uid))&link=in.(\(inExpr))",
                method: "PATCH",
                body: payload,
                prefer: "return=representation"
            )
            if (200..<300).contains(patchHttp.statusCode),
               let updated = patchObj as? [[String: Any]], !updated.isEmpty {
                return
            }
        }

        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/favorites",
            method: "POST",
            body: payload
        )
        try ensureSuccess(obj, http)
    }

    /**
     * Elimina un título de los favoritos del usuario en Supabase coincidiendo por cualquier variante de link y opcionalmente por título.
     *
     * @param mediaId Identificador o link del título multimedia a eliminar.
     * @param title Título opcional para limpiar registros legados guardados con otra clave.
     * @throws Error de red o de servidor si falla la petición DELETE.
     */
    func removeFavorite(mediaId: String, title: String? = nil) async throws {
        guard let uid = userId else { throw URLError(.userAuthenticationRequired) }
        let uidEnc = encodeQueryValue(uid)
        let candidates = linkCandidates(for: mediaId)
        let inExpr = candidates.map { postgrestQuotedEncoded($0) }.joined(separator: ",")
        let filter: String
        if let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let titleQuoted = postgrestQuotedEncoded(title)
            if !inExpr.isEmpty {
                filter = "or=(link.in.(\(inExpr)),title.eq.\(titleQuoted))"
            } else {
                filter = "title=eq.\(encodeQueryValue(title))"
            }
        } else {
            filter = "link=in.(\(inExpr))"
        }
        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/favorites?user_id=eq.\(uidEnc)&\(filter)",
            method: "DELETE"
        )
        try ensureSuccess(obj, http)
    }

    // MARK: - Vistos
    /**
     * Obtiene la lista de títulos marcados como vistos desde Supabase (ordenados del más reciente al más antiguo),
     * usando la caché local de esa cuenta únicamente como respaldo offline si falla la conexión.
     *
     * @return Arreglo de MediaItem vistos por el usuario.
     * @throws Error de autenticación si no hay sesión válida.
     */
    func getWatched() async throws -> [MediaItem] {
        guard let uid = userId else { return [] }
        do {
            let (obj, http) = try await executeAuthenticatedJSON(
                path: "/rest/v1/watched?user_id=eq.\(encodeQueryValue(uid))&order=created_at.desc&select=*"
            )
            try ensureSuccess(obj, http)
            guard let arr = obj as? [[String: Any]] else { return [] }
            let items = parseMediaItems(from: arr)
            saveCachedWatched(items, uid: uid)
            return items
        } catch {
            print("[Supabase] Error cargando vistos remotos, usando caché local: \(error.localizedDescription)")
            return loadCachedWatched(uid: uid)
        }
    }

    /**
     * Registra o actualiza un título como visto en la tabla watched de Supabase y actualiza la caché local de la cuenta.
     *
     * @param item Película o serie MediaItem a marcar como vista.
     * @throws Error de red o de servidor si falla la escritura en Supabase.
     */
    func addWatched(_ item: MediaItem) async throws {
        guard let uid = userId else { throw URLError(.userAuthenticationRequired) }
        let linkVal = canonicalWatchedLink(for: item)
        let candidates = linkCandidates(for: item.remoteKey, isSeries: item.isSeries)
        let inExpr = candidates.map { postgrestQuotedEncoded($0) }.joined(separator: ",")
        let normalizedItem = MediaItem(
            id: item.tmdbId.map(String.init) ?? linkVal,
            title: item.title,
            type: item.isSeries ? "serie" : "movie",
            posterUrl: item.posterUrl,
            backdropUrl: item.backdropUrl ?? item.posterUrl,
            year: item.year,
            rating: item.rating ?? "0.0",
            info: item.isSeries ? "Serie" : "Película",
            synopsis: item.synopsis,
            link: linkVal,
            platform: item.platform ?? ""
        )

        let updatePayload: [String: Any] = [
            "title": normalizedItem.title,
            "poster_url": normalizedItem.posterUrl ?? "",
            "rating": normalizedItem.rating ?? "0.0",
            "media_type": normalizedItem.isSeries ? "serie" : "movie",
            "platform": normalizedItem.platform ?? ""
        ]

        // Actualizar si ya existe bajo formato numérico ("81188") o URI ("tmdb://movie/81188") sin violar UNIQUE(user_id, link)
        if !inExpr.isEmpty {
            let (patchObj, patchHttp) = try await executeAuthenticatedJSON(
                path: "/rest/v1/watched?user_id=eq.\(encodeQueryValue(uid))&link=in.(\(inExpr))",
                method: "PATCH",
                body: updatePayload,
                prefer: "return=representation"
            )
            if (200..<300).contains(patchHttp.statusCode),
               let updated = patchObj as? [[String: Any]], !updated.isEmpty {
                appendCachedWatched(normalizedItem, uid: uid)
                return
            }
        }

        var insertPayload = updatePayload
        insertPayload["user_id"] = uid
        insertPayload["link"] = linkVal

        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/watched?on_conflict=user_id,link",
            method: "POST",
            body: insertPayload,
            prefer: "resolution=merge-duplicates"
        )
        try ensureSuccess(obj, http)
        appendCachedWatched(normalizedItem, uid: uid)
    }

    /**
     * Quita un título del historial de vistos del usuario en Supabase (cubriendo variantes numéricas y `tmdb://`) y de la caché local.
     *
     * @param mediaId Identificador o link del contenido a eliminar de vistos.
     * @param title Título opcional para garantizar el borrado incluso si la clave difería.
     * @throws Error de red o de servidor si falla la petición DELETE.
     */
    func removeWatched(mediaId: String, title: String? = nil) async throws {
        guard let uid = userId else { throw URLError(.userAuthenticationRequired) }
        let uidEnc = encodeQueryValue(uid)
        let candidates = linkCandidates(for: mediaId)
        let inExpr = candidates.map { postgrestQuotedEncoded($0) }.joined(separator: ",")
        let filter: String
        if let title, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let titleQuoted = postgrestQuotedEncoded(title)
            if !inExpr.isEmpty {
                filter = "or=(link.in.(\(inExpr)),title.eq.\(titleQuoted))"
            } else {
                filter = "title=eq.\(encodeQueryValue(title))"
            }
        } else {
            filter = "link=in.(\(inExpr))"
        }
        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/watched?user_id=eq.\(uidEnc)&\(filter)",
            method: "DELETE"
        )
        try ensureSuccess(obj, http)
        removeCachedWatched(mediaId: mediaId, title: title, uid: uid)
    }

    /**
     * Recupera la copia en caché local de los títulos vistos para un identificador de usuario concreto.
     *
     * @param uid Identificador único del usuario en Supabase.
     * @return Arreglo de MediaItem almacenados en caché, o vacío si no hay datos previos.
     */
    private func loadCachedWatched(uid: String) -> [MediaItem] {
        guard let data = defaults.data(forKey: "\(Keys.cachedWatchedPrefix)\(uid)"),
              let items = try? JSONDecoder().decode([MediaItem].self, from: data) else {
            return []
        }
        return items
    }

    /**
     * Guarda en UserDefaults una copia en caché JSON de los títulos vistos del usuario.
     *
     * @param items Arreglo de MediaItem vistos a cachear.
     * @param uid Identificador único del usuario propietario de la caché.
     */
    private func saveCachedWatched(_ items: [MediaItem], uid: String) {
        if let data = try? JSONEncoder().encode(items) {
            defaults.set(data, forKey: "\(Keys.cachedWatchedPrefix)\(uid)")
        }
    }

    /**
     * Añade un elemento al principio de la caché local de vistos de la cuenta evitando duplicados.
     *
     * @param item Elemento MediaItem recién marcado como visto.
     * @param uid Identificador de usuario propietario de la caché.
     */
    private func appendCachedWatched(_ item: MediaItem, uid: String) {
        var cached = loadCachedWatched(uid: uid)
        cached.removeAll { $0.matches(item) }
        cached.insert(item, at: 0)
        saveCachedWatched(cached, uid: uid)
    }

    /**
     * Elimina un título de la caché local de vistos de la cuenta tras borrarlo en Supabase.
     *
     * @param mediaId Identificador o link del contenido eliminado.
     * @param title Título opcional para coincidencia adicional.
     * @param uid Identificador de usuario propietario de la caché.
     */
    private func removeCachedWatched(mediaId: String, title: String?, uid: String) {
        let candidateSet = Set(linkCandidates(for: mediaId))
        let targetTmdbId = MediaItem.extractTmdbId(from: mediaId)
        var cached = loadCachedWatched(uid: uid)
        cached.removeAll { item in
            candidateSet.contains(item.id) ||
            (item.link != nil && candidateSet.contains(item.link!)) ||
            candidateSet.contains(item.remoteKey) ||
            (targetTmdbId != nil && item.tmdbId == targetTmdbId) ||
            (title != nil && !title!.isEmpty && item.title.caseInsensitiveCompare(title!) == .orderedSame)
        }
        saveCachedWatched(cached, uid: uid)
    }

    // MARK: - Continuar Viendo
    /**
     * Obtiene desde Supabase los registros de "Continuar viendo" ligados a la cuenta actual ordenados por marca temporal descendente.
     *
     * @return Arreglo de ContinueWatchingRecord sincronizados en la nube.
     * @throws Error de red o de servidor si falla la consulta HTTP.
     */
    func getContinueWatching() async throws -> [ContinueWatchingRecord] {
        guard let uid = userId else { return [] }
        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/continue_watching?user_id=eq.\(encodeQueryValue(uid))&order=last_watched_timestamp.desc&select=*"
        )
        try ensureSuccess(obj, http)
        guard let arr = obj as? [[String: Any]] else { return [] }
        return arr.compactMap { row in
            guard let mediaId = nonEmptyString(row["media_id"]) else { return nil }
            let rawType = nonEmptyString(row["media_type"]) ?? "movie"
            let poster = MediaItem.normalizePosterUrl(nonEmptyString(row["poster_url"])) ?? ""
            return ContinueWatchingRecord(
                id: (row["id"] as? NSNumber)?.int64Value ?? 0,
                mediaId: mediaId,
                title: nonEmptyString(row["title"]) ?? "Contenido",
                posterUrl: poster,
                videoUrl: nonEmptyString(row["video_url"]) ?? "",
                mediaType: MediaItem.normalizeMediaType(rawType),
                currentPositionMs: (row["current_position_ms"] as? NSNumber)?.int64Value ?? 0,
                durationMs: (row["duration_ms"] as? NSNumber)?.int64Value ?? 0,
                currentMinute: (row["current_minute"] as? NSNumber)?.intValue ?? 0,
                season: (row["season"] as? NSNumber)?.intValue,
                episode: (row["episode"] as? NSNumber)?.intValue,
                lastWatchedTimestamp: (row["last_watched_timestamp"] as? NSNumber)?.int64Value ?? 0
            )
        }
    }

    /**
     * Inserta o actualiza el progreso de visualización en la tabla continue_watching de Supabase para la cuenta actual.
     *
     * @param record Registro ContinueWatchingRecord con posición, duración y timestamp actualizados.
     * @throws Error de red o de servidor si falla el upsert en Supabase.
     */
    func saveContinueWatching(_ record: ContinueWatchingRecord) async throws {
        guard let uid = userId else { throw URLError(.userAuthenticationRequired) }
        var body: [String: Any] = [
            "user_id": uid,
            "media_id": record.mediaId,
            "title": record.title,
            "poster_url": record.posterUrl,
            "video_url": record.videoUrl,
            "media_type": MediaItem.normalizeMediaType(record.mediaType),
            "current_position_ms": record.currentPositionMs,
            "duration_ms": record.durationMs,
            "current_minute": record.currentMinute,
            "last_watched_timestamp": record.lastWatchedTimestamp
        ]
        if let season = record.season { body["season"] = season }
        if let episode = record.episode { body["episode"] = episode }

        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/continue_watching?on_conflict=user_id,media_id",
            method: "POST",
            body: body,
            prefer: "resolution=merge-duplicates"
        )

        if (200..<300).contains(http.statusCode) {
            return
        }

        // Respaldo seguro por si cambia la restricción ON CONFLICT en PostgreSQL
        let (patchObj, patchHttp) = try await executeAuthenticatedJSON(
            path: "/rest/v1/continue_watching?user_id=eq.\(encodeQueryValue(uid))&media_id=eq.\(encodeQueryValue(record.mediaId))",
            method: "PATCH",
            body: body,
            prefer: "return=representation"
        )
        if (200..<300).contains(patchHttp.statusCode),
           let updated = patchObj as? [[String: Any]], !updated.isEmpty {
            return
        }

        let (postObj, postHttp) = try await executeAuthenticatedJSON(
            path: "/rest/v1/continue_watching",
            method: "POST",
            body: body
        )
        try ensureSuccess(postObj, postHttp)
    }

    /**
     * Elimina un registro de la tabla continue_watching de Supabase para el usuario actual.
     *
     * @param mediaId Identificador del contenido multimedia a retirar.
     * @throws Error de red o de servidor si falla la petición DELETE.
     */
    func removeContinueWatching(mediaId: String) async throws {
        guard let uid = userId else { throw URLError(.userAuthenticationRequired) }
        let candidates = linkCandidates(for: mediaId)
        let inExpr = candidates.map { postgrestQuotedEncoded($0) }.joined(separator: ",")
        let filter = inExpr.isEmpty ? "media_id=eq.\(encodeQueryValue(mediaId))" : "media_id=in.(\(inExpr))"
        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/continue_watching?user_id=eq.\(encodeQueryValue(uid))&\(filter)",
            method: "DELETE"
        )
        try ensureSuccess(obj, http)
    }

    // MARK: - Listas de Usuario
    /**
     * Recupera todas las listas personalizadas creadas por el usuario autenticado en Supabase con el conteo de elementos.
     *
     * @return Arreglo de UserListRecord pertenecientes al usuario.
     * @throws Error de red o de servidor si falla la consulta HTTP.
     */
    func getUserLists() async throws -> [UserListRecord] {
        guard let uid = userId else { return [] }
        let uidEnc = encodeQueryValue(uid)
        let (objCount, httpCount) = try await executeAuthenticatedJSON(
            path: "/rest/v1/user_lists?user_id=eq.\(uidEnc)&order=created_at.desc&select=*,list_items(count)"
        )
        let arr: [[String: Any]]
        if (200..<300).contains(httpCount.statusCode), let parsed = objCount as? [[String: Any]] {
            arr = parsed
        } else {
            let (obj, http) = try await executeAuthenticatedJSON(
                path: "/rest/v1/user_lists?user_id=eq.\(uidEnc)&order=created_at.desc&select=*"
            )
            try ensureSuccess(obj, http)
            guard let parsed = obj as? [[String: Any]] else { return [] }
            arr = parsed
        }

        return arr.map { row in
            var countVal = (row["item_count"] as? NSNumber)?.intValue ?? 0
            if let listItemsCount = row["list_items"] as? [[String: Any]],
               let first = listItemsCount.first,
               let c = (first["count"] as? NSNumber)?.intValue {
                countVal = c
            }
            return UserListRecord(
                id: nonEmptyString(row["id"]) ?? UUID().uuidString,
                userId: nonEmptyString(row["user_id"]) ?? uid,
                name: nonEmptyString(row["name"]) ?? "Lista",
                description: row["description"] as? String ?? "",
                isPublic: row["is_public"] as? Bool ?? true,
                shareCode: row["share_code"] as? String ?? "",
                itemCount: countVal
            )
        }
    }

    /**
     * Crea una nueva lista personalizada pública en Supabase generando automáticamente un código compartible LST-XXXXXX.
     *
     * @param name Nombre visible de la nueva lista.
     * @param description Descripción breve de la lista.
     * @return Registro UserListRecord creado con su id y shareCode.
     * @throws URLError(.userAuthenticationRequired) si no hay sesión iniciada o error de red/servidor.
     */
    func createUserList(name: String, description: String) async throws -> UserListRecord {
        guard let uid = userId else { throw URLError(.userAuthenticationRequired) }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanDesc = description.trimmingCharacters(in: .whitespacesAndNewlines)
        let shareCode = "LST-\(String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(6)).uppercased())"
        let body: [String: Any] = [
            "user_id": uid,
            "name": cleanName,
            "description": cleanDesc,
            "is_public": true,
            "share_code": shareCode
        ]
        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/user_lists",
            method: "POST",
            body: body,
            prefer: "return=representation"
        )
        try ensureSuccess(obj, http)
        if let arr = obj as? [[String: Any]], let row = arr.first {
            return UserListRecord(
                id: nonEmptyString(row["id"]) ?? UUID().uuidString,
                userId: uid,
                name: nonEmptyString(row["name"]) ?? cleanName,
                description: row["description"] as? String ?? cleanDesc,
                isPublic: row["is_public"] as? Bool ?? true,
                shareCode: row["share_code"] as? String ?? shareCode,
                itemCount: 0
            )
        }
        return UserListRecord(id: UUID().uuidString, userId: uid, name: cleanName, description: cleanDesc, isPublic: true, shareCode: shareCode)
    }

    /**
     * Elimina permanentemente una lista personalizada del usuario actual en Supabase.
     *
     * @param listId Identificador único de la lista a borrar.
     * @throws Error de red o de servidor si falla la petición DELETE.
     */
    func deleteUserList(listId: String) async throws {
        guard let uid = userId else { throw URLError(.userAuthenticationRequired) }
        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/user_lists?id=eq.\(encodeQueryValue(listId))&user_id=eq.\(encodeQueryValue(uid))",
            method: "DELETE"
        )
        try ensureSuccess(obj, http)
    }

    /**
     * Obtiene todos los elementos multimedia contenidos dentro de una lista personalizada.
     *
     * @param listId Identificador de la lista en Supabase.
     * @return Arreglo de MediaItem incluidos en dicha lista.
     * @throws Error de red o de servidor si falla la consulta HTTP.
     */
    func getListItems(listId: String) async throws -> [MediaItem] {
        let path = "/rest/v1/list_items?list_id=eq.\(encodeQueryValue(listId))&order=added_at.desc&select=*"
        let (obj, http): (Any, HTTPURLResponse)
        if isLoggedIn {
            (obj, http) = try await executeAuthenticatedJSON(path: path)
        } else {
            let req = try makeRequest(path: path, useUserToken: false)
            (obj, http) = try await executeJSON(req)
        }
        try ensureSuccess(obj, http)
        guard let arr = obj as? [[String: Any]] else { return [] }
        return parseMediaItems(from: arr)
    }

    /**
     * Añade o actualiza una película o serie en una lista personalizada dentro de la tabla list_items de Supabase.
     *
     * @param listId Identificador de la lista destino.
     * @param item Elemento MediaItem a insertar en la lista.
     * @throws Error de red o de servidor si falla el guardado en Supabase.
     */
    func addMediaToList(listId: String, item: MediaItem) async throws {
        let mediaIdVal = item.tmdbId.map(String.init) ?? item.remoteKey
        let candidates = linkCandidates(for: item.remoteKey, isSeries: item.isSeries)
        let inExpr = candidates.map { postgrestQuotedEncoded($0) }.joined(separator: ",")
        let payload: [String: Any] = [
            "list_id": listId,
            "media_id": mediaIdVal,
            "title": item.title,
            "media_type": item.isSeries ? "serie" : "movie",
            "poster_url": item.posterUrl ?? "",
            "rating": item.rating ?? "0.0"
        ]

        if !inExpr.isEmpty {
            let (patchObj, patchHttp) = try await executeAuthenticatedJSON(
                path: "/rest/v1/list_items?list_id=eq.\(encodeQueryValue(listId))&media_id=in.(\(inExpr))",
                method: "PATCH",
                body: [
                    "title": item.title,
                    "media_type": item.isSeries ? "serie" : "movie",
                    "poster_url": item.posterUrl ?? "",
                    "rating": item.rating ?? "0.0"
                ],
                prefer: "return=representation"
            )
            if (200..<300).contains(patchHttp.statusCode),
               let updated = patchObj as? [[String: Any]], !updated.isEmpty {
                return
            }
        }

        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/list_items?on_conflict=list_id,media_id",
            method: "POST",
            body: payload,
            prefer: "resolution=merge-duplicates"
        )
        try ensureSuccess(obj, http)
    }

    /**
     * Elimina un título concreto de una lista personalizada en Supabase cubriendo variantes de media_id.
     *
     * @param listId Identificador de la lista origen.
     * @param mediaId Identificador del título multimedia a quitar.
     * @throws Error de red o de servidor si falla la petición DELETE.
     */
    func removeMediaFromList(listId: String, mediaId: String) async throws {
        let candidates = linkCandidates(for: mediaId)
        let inExpr = candidates.map { postgrestQuotedEncoded($0) }.joined(separator: ",")
        let filter = inExpr.isEmpty ? "media_id=eq.\(encodeQueryValue(mediaId))" : "media_id=in.(\(inExpr))"
        let (obj, http) = try await executeAuthenticatedJSON(
            path: "/rest/v1/list_items?list_id=eq.\(encodeQueryValue(listId))&\(filter)",
            method: "DELETE"
        )
        try ensureSuccess(obj, http)
    }

    /**
     * Busca una lista pública compartida por otro usuario mediante su código compartible (share_code) o ID.
     *
     * @param codeOrId Código compartible introducido por el usuario (por ejemplo, "LST-1A2B3C").
     * @return Registro UserListRecord encontrado, o nil si no existe ninguna coincidencia.
     * @throws Error de red si falla la consulta HTTP.
     */
    func getSharedList(codeOrId: String) async throws -> UserListRecord? {
        let clean = codeOrId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return nil }
        let filter = clean.uppercased().hasPrefix("LST-")
            ? "share_code=eq.\(encodeQueryValue(clean.uppercased()))"
            : "id=eq.\(encodeQueryValue(clean))"
        let path = "/rest/v1/user_lists?\(filter)&select=*"
        let (obj, http): (Any, HTTPURLResponse)
        if isLoggedIn {
            (obj, http) = try await executeAuthenticatedJSON(path: path)
        } else {
            let req = try makeRequest(path: path, useUserToken: false)
            (obj, http) = try await executeJSON(req)
        }
        guard (200..<300).contains(http.statusCode),
              let arr = obj as? [[String: Any]],
              let row = arr.first else {
            return nil
        }
        return UserListRecord(
            id: nonEmptyString(row["id"]) ?? "",
            userId: nonEmptyString(row["user_id"]) ?? "",
            name: nonEmptyString(row["name"]) ?? "Lista",
            description: row["description"] as? String ?? "",
            isPublic: row["is_public"] as? Bool ?? true,
            shareCode: row["share_code"] as? String ?? clean,
            itemCount: (row["item_count"] as? NSNumber)?.intValue ?? 0
        )
    }

    // MARK: - Streams Personalizados
    /**
     * Consulta los streams privados activos en la tabla custom_streams filtrados por película o episodio.
     *
     * @param imdbId Identificador IMDb opcional del contenido.
     * @param tmdbId Identificador numérico TMDB opcional (se usa si no hay imdbId).
     * @param mediaType Tipo de medio ("movie" o "serie").
     * @param season Número de temporada opcional (solo para series).
     * @param episode Número de episodio opcional (solo para series).
     * @return Arreglo de CustomStreamRecord activos encontrados.
     * @throws Error de red si falla la consulta HTTP.
     */
    func getCustomStreams(
        imdbId: String?,
        tmdbId: Int?,
        mediaType: String,
        season: Int?,
        episode: Int?
    ) async throws -> [CustomStreamRecord] {
        var filters: [String] = ["active=eq.true"]
        if let imdbId, !imdbId.isEmpty {
            filters.append("imdb_id=eq.\(encodeQueryValue(imdbId))")
        } else if let tmdbId {
            filters.append("tmdb_id=eq.\(tmdbId)")
        } else {
            return []
        }
        if let season { filters.append("season=eq.\(season)") }
        if let episode { filters.append("episode=eq.\(episode)") }

        let query = filters.joined(separator: "&")
        let req = try makeRequest(
            path: "/rest/v1/custom_streams?\(query)&select=*",
            useUserToken: false
        )
        let (obj, http) = try await executeJSON(req)
        guard (200..<300).contains(http.statusCode), let arr = obj as? [[String: Any]] else { return [] }
        return arr.compactMap { row in
            guard let url = row["stream_url"] as? String, !url.isEmpty else { return nil }
            return CustomStreamRecord(
                id: (row["id"] as? NSNumber)?.int64Value ?? 0,
                imdbId: row["imdb_id"] as? String ?? (imdbId ?? ""),
                tmdbId: (row["tmdb_id"] as? NSNumber)?.intValue,
                mediaType: row["media_type"] as? String ?? mediaType,
                season: (row["season"] as? NSNumber)?.intValue,
                episode: (row["episode"] as? NSNumber)?.intValue,
                title: row["title"] as? String ?? "Servidor Propio",
                streamUrl: url,
                serverName: row["server_name"] as? String ?? "StreamPlay",
                quality: row["quality"] as? String ?? "1080p",
                language: row["language"] as? String ?? "Castellano",
                active: row["active"] as? Bool ?? true
            )
        }
    }
}
