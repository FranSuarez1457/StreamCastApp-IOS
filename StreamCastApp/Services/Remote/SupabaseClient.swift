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
    private let session = URLSession.shared

    private enum Keys {
        static let accessToken = "sb_access_token"
        static let refreshToken = "sb_refresh_token"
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
    var userId: String? { defaults.string(forKey: Keys.userId) }

    /**
     * Cierra la sesión activa eliminando tokens, perfil y clave Real-Debrid de UserDefaults y del estado en memoria.
     */
    func logout() {
        [Keys.accessToken, Keys.refreshToken, Keys.userId, Keys.userEmail, Keys.userName, Keys.userUsername, Keys.realDebrid].forEach {
            defaults.removeObject(forKey: $0)
        }
        isLoggedIn = false
        currentUser = nil
        realDebridKey = nil
    }

    // MARK: - Helpers HTTP
    /**
     * Construye una petición HTTP URLRequest dirigida a Supabase con cabeceras de API Key, autorización y cuerpo JSON.
     *
     * @param path Ruta relativa del endpoint de Supabase (Auth o PostgREST).
     * @param method Verbo HTTP ("GET", "POST", "PATCH" o "DELETE").
     * @param body Objeto serializable a JSON para el cuerpo de la petición (opcional).
     * @param prefer Valor opcional de la cabecera HTTP Prefer (por ejemplo, "resolution=merge-duplicates").
     * @param useUserToken Indica si debe autenticarse con el JWT del usuario (true) o con la anonKey pública (false).
     * @return Instancia URLRequest lista para ejecutarse.
     * @throws URLError o error de serialización JSON si la URL o el cuerpo son inválidos.
     */
    private func makeRequest(
        path: String,
        method: String = "GET",
        body: Any? = nil,
        prefer: String? = nil,
        useUserToken: Bool = true
    ) throws -> URLRequest {
        guard let url = URL(string: "\(Constants.supabaseURL)\(path)") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(Constants.supabaseAnonKey, forHTTPHeaderField: "apikey")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let bearer = (useUserToken ? accessToken : nil) ?? Constants.supabaseAnonKey
        request.setValue("Bearer \(bearer)", forHTTPHeaderField: "Authorization")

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
        let parsed = try JSONSerialization.jsonObject(with: data)
        return (parsed, http)
    }

    // MARK: - Auth
    /**
     * Inicia sesión de usuario en Supabase Auth mediante correo y contraseña y persiste la sesión localmente.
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
        let userDict = dict["user"] as? [String: Any] ?? [:]
        let uid = userDict["id"] as? String ?? ""
        let meta = userDict["user_metadata"] as? [String: Any] ?? [:]
        let fullName = meta["full_name"] as? String ?? meta["name"] as? String ?? cleanEmail
        let username = meta["username"] as? String ?? cleanEmail.components(separatedBy: "@").first ?? "usuario"

        defaults.set(access, forKey: Keys.accessToken)
        defaults.set(refresh, forKey: Keys.refreshToken)
        defaults.set(uid, forKey: Keys.userId)
        defaults.set(cleanEmail, forKey: Keys.userEmail)
        defaults.set(fullName, forKey: Keys.userName)
        defaults.set(username, forKey: Keys.userUsername)

        let profile = UserProfile(id: uid, name: fullName, username: username, email: cleanEmail)
        self.currentUser = profile
        self.isLoggedIn = true

        _ = try? await fetchRealDebridKey()
        return profile
    }

    /**
     * Registra un nuevo usuario en Supabase Auth comprobando primero que el username no esté ocupado y creando su perfil.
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
            path: "/rest/v1/profiles?username=eq.\(cleanUser)&select=id",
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
            defaults.set(access, forKey: Keys.accessToken)
            defaults.set(dict["refresh_token"] as? String ?? "", forKey: Keys.refreshToken)
            defaults.set(uid, forKey: Keys.userId)
            defaults.set(cleanEmail, forKey: Keys.userEmail)
            defaults.set(fullName, forKey: Keys.userName)
            defaults.set(cleanUser, forKey: Keys.userUsername)

            let upsertReq = try makeRequest(
                path: "/rest/v1/profiles",
                method: "POST",
                body: ["id": uid, "username": cleanUser, "full_name": fullName],
                prefer: "resolution=merge-duplicates"
            )
            _ = try? await executeJSON(upsertReq)

            let profile = UserProfile(id: uid, name: fullName, username: cleanUser, email: cleanEmail)
            self.currentUser = profile
            self.isLoggedIn = true
            return profile
        }

        return try await signIn(email: cleanEmail, password: password)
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
        let req = try makeRequest(path: "/rest/v1/profiles?id=eq.\(uid)&select=real_debrid_key")
        let (obj, http) = try await executeJSON(req)
        guard (200..<300).contains(http.statusCode),
              let arr = obj as? [[String: Any]],
              let key = arr.first?["real_debrid_key"] as? String else {
            return realDebridKey
        }
        let clean = key.trimmingCharacters(in: .whitespacesAndNewlines)
        defaults.set(clean, forKey: Keys.realDebrid)
        self.realDebridKey = clean.isEmpty ? nil : clean
        return self.realDebridKey
    }

    /**
     * Actualiza la API Key de Real-Debrid del usuario en la tabla profiles de Supabase y en UserDefaults.
     *
     * @param key Token API de Real-Debrid introducido por el usuario.
     * @throws URLError si Supabase responde con un código HTTP de error.
     */
    func saveRealDebridKey(_ key: String) async throws {
        guard let uid = userId else { return }
        let clean = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let req = try makeRequest(
            path: "/rest/v1/profiles?id=eq.\(uid)",
            method: "PATCH",
            body: ["real_debrid_key": clean]
        )
        let (_, http) = try await executeJSON(req)
        guard (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        defaults.set(clean, forKey: Keys.realDebrid)
        self.realDebridKey = clean.isEmpty ? nil : clean
    }

    // MARK: - Favoritos
    /**
     * Obtiene la lista de títulos marcados como favoritos ("Mi Lista") del usuario autenticado.
     *
     * @return Arreglo de MediaItem guardados en favoritos.
     * @throws Error de red si falla la consulta a Supabase.
     */
    func getFavorites() async throws -> [MediaItem] {
        guard let uid = userId else { return [] }
        let req = try makeRequest(path: "/rest/v1/favorites?user_id=eq.\(uid)&select=*")
        let (obj, http) = try await executeJSON(req)
        guard (200..<300).contains(http.statusCode), let arr = obj as? [[String: Any]] else { return [] }
        return arr.map { row in
            MediaItem(
                id: row["media_id"] as? String ?? "",
                title: row["title"] as? String ?? "",
                type: row["media_type"] as? String ?? "movie",
                posterUrl: row["poster_url"] as? String,
                year: row["year"] as? String,
                rating: row["rating"] as? String
            )
        }
    }

    /**
     * Añade o actualiza un título en la tabla favorites de Supabase para el usuario actual.
     *
     * @param item Película o serie MediaItem a añadir a favoritos.
     * @throws Error de red si falla el guardado en Supabase.
     */
    func addFavorite(_ item: MediaItem) async throws {
        guard let uid = userId else { return }
        let body: [String: Any] = [
            "user_id": uid,
            "media_id": item.id,
            "title": item.title,
            "media_type": item.type,
            "poster_url": item.posterUrl ?? "",
            "year": item.year ?? "",
            "rating": item.rating ?? ""
        ]
        let req = try makeRequest(
            path: "/rest/v1/favorites",
            method: "POST",
            body: body,
            prefer: "resolution=merge-duplicates"
        )
        _ = try await executeJSON(req)
    }

    /**
     * Elimina un título de los favoritos del usuario en Supabase.
     *
     * @param mediaId Identificador del título multimedia a eliminar.
     * @throws Error de red si falla la petición DELETE.
     */
    func removeFavorite(mediaId: String) async throws {
        guard let uid = userId else { return }
        let req = try makeRequest(
            path: "/rest/v1/favorites?user_id=eq.\(uid)&media_id=eq.\(mediaId)",
            method: "DELETE"
        )
        _ = try await executeJSON(req)
    }

    // MARK: - Vistos
    /**
     * Obtiene la lista de títulos marcados como vistos desde Supabase, usando caché local offline como respaldo.
     *
     * @return Arreglo de MediaItem vistos por el usuario.
     * @throws Error de red si falla la ejecución de la petición.
     */
    func getWatched() async throws -> [MediaItem] {
        guard let uid = userId else { return [] }
        let req = try makeRequest(path: "/rest/v1/watched?user_id=eq.\(uid)&select=*")
        let (obj, http) = try await executeJSON(req)
        guard (200..<300).contains(http.statusCode), let arr = obj as? [[String: Any]] else {
            return loadCachedWatched(uid: uid)
        }
        let items = arr.map { row in
            MediaItem(
                id: row["media_id"] as? String ?? "",
                title: row["title"] as? String ?? "",
                type: row["media_type"] as? String ?? "movie",
                posterUrl: row["poster_url"] as? String,
                year: row["year"] as? String,
                rating: row["rating"] as? String
            )
        }
        saveCachedWatched(items, uid: uid)
        return items
    }

    /**
     * Registra un título como visto en la tabla watched de Supabase.
     *
     * @param item Película o serie MediaItem a marcar como vista.
     * @throws Error de red si falla la escritura en Supabase.
     */
    func addWatched(_ item: MediaItem) async throws {
        guard let uid = userId else { return }
        let body: [String: Any] = [
            "user_id": uid,
            "media_id": item.id,
            "title": item.title,
            "media_type": item.type,
            "poster_url": item.posterUrl ?? "",
            "year": item.year ?? "",
            "rating": item.rating ?? ""
        ]
        let req = try makeRequest(
            path: "/rest/v1/watched",
            method: "POST",
            body: body,
            prefer: "resolution=merge-duplicates"
        )
        _ = try await executeJSON(req)
    }

    /**
     * Quita un título del historial de vistos del usuario en Supabase.
     *
     * @param mediaId Identificador del contenido a eliminar de vistos.
     * @throws Error de red si falla la petición DELETE.
     */
    func removeWatched(mediaId: String) async throws {
        guard let uid = userId else { return }
        let req = try makeRequest(
            path: "/rest/v1/watched?user_id=eq.\(uid)&media_id=eq.\(mediaId)",
            method: "DELETE"
        )
        _ = try await executeJSON(req)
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

    // MARK: - Continuar Viendo
    /**
     * Obtiene desde Supabase los registros de "Continuar viendo" ordenados por marca temporal descendente.
     *
     * @return Arreglo de ContinueWatchingRecord sincronizados en la nube.
     * @throws Error de red si falla la consulta HTTP.
     */
    func getContinueWatching() async throws -> [ContinueWatchingRecord] {
        guard let uid = userId else { return [] }
        let req = try makeRequest(path: "/rest/v1/continue_watching?user_id=eq.\(uid)&order=last_watched_timestamp.desc&select=*")
        let (obj, http) = try await executeJSON(req)
        guard (200..<300).contains(http.statusCode), let arr = obj as? [[String: Any]] else {
            throw URLError(.badServerResponse)
        }
        return arr.map { row in
            ContinueWatchingRecord(
                id: (row["id"] as? NSNumber)?.int64Value ?? 0,
                mediaId: row["media_id"] as? String ?? "",
                title: row["title"] as? String ?? "",
                posterUrl: row["poster_url"] as? String ?? "",
                videoUrl: row["video_url"] as? String ?? "",
                mediaType: row["media_type"] as? String ?? "movie",
                currentPositionMs: (row["current_position_ms"] as? NSNumber)?.int64Value ?? 0,
                durationMs: (row["duration_ms"] as? NSNumber)?.int64Value ?? 0,
                currentMinute: row["current_minute"] as? Int ?? 0,
                season: row["season"] as? Int,
                episode: row["episode"] as? Int,
                lastWatchedTimestamp: (row["last_watched_timestamp"] as? NSNumber)?.int64Value ?? 0
            )
        }
    }

    /**
     * Inserta o actualiza el progreso de visualización en la tabla continue_watching de Supabase.
     *
     * @param record Registro ContinueWatchingRecord con posición, duración y timestamp actualizados.
     * @throws Error de red si falla el upsert en Supabase.
     */
    func saveContinueWatching(_ record: ContinueWatchingRecord) async throws {
        guard let uid = userId else { return }
        var body: [String: Any] = [
            "user_id": uid,
            "media_id": record.mediaId,
            "title": record.title,
            "poster_url": record.posterUrl,
            "video_url": record.videoUrl,
            "media_type": record.mediaType,
            "current_position_ms": record.currentPositionMs,
            "duration_ms": record.durationMs,
            "current_minute": record.currentMinute,
            "last_watched_timestamp": record.lastWatchedTimestamp
        ]
        if let season = record.season { body["season"] = season }
        if let episode = record.episode { body["episode"] = episode }

        let req = try makeRequest(
            path: "/rest/v1/continue_watching?on_conflict=user_id,media_id",
            method: "POST",
            body: body,
            prefer: "resolution=merge-duplicates"
        )
        _ = try await executeJSON(req)
    }

    /**
     * Elimina un registro de la tabla continue_watching de Supabase para el usuario actual.
     *
     * @param mediaId Identificador del contenido multimedia a retirar.
     * @throws Error de red si falla la petición DELETE.
     */
    func removeContinueWatching(mediaId: String) async throws {
        guard let uid = userId else { return }
        let req = try makeRequest(
            path: "/rest/v1/continue_watching?user_id=eq.\(uid)&media_id=eq.\(mediaId)",
            method: "DELETE"
        )
        _ = try await executeJSON(req)
    }

    // MARK: - Listas de Usuario
    /**
     * Recupera todas las listas personalizadas creadas por el usuario autenticado en Supabase.
     *
     * @return Arreglo de UserListRecord pertenecientes al usuario.
     * @throws Error de red si falla la consulta HTTP.
     */
    func getUserLists() async throws -> [UserListRecord] {
        guard let uid = userId else { return [] }
        let req = try makeRequest(path: "/rest/v1/user_lists?user_id=eq.\(uid)&select=*")
        let (obj, http) = try await executeJSON(req)
        guard (200..<300).contains(http.statusCode), let arr = obj as? [[String: Any]] else { return [] }
        return arr.map { row in
            UserListRecord(
                id: row["id"] as? String ?? UUID().uuidString,
                userId: row["user_id"] as? String ?? uid,
                name: row["name"] as? String ?? "Lista",
                description: row["description"] as? String ?? "",
                isPublic: row["is_public"] as? Bool ?? true,
                shareCode: row["share_code"] as? String ?? "",
                itemCount: row["item_count"] as? Int ?? 0
            )
        }
    }

    /**
     * Crea una nueva lista personalizada pública en Supabase generando automáticamente un código compartible LST-XXXXXX.
     *
     * @param name Nombre visible de la nueva lista.
     * @param description Descripción breve de la lista.
     * @return Registro UserListRecord creado con su id y shareCode.
     * @throws URLError(.userAuthenticationRequired) si no hay sesión iniciada o error de red.
     */
    func createUserList(name: String, description: String) async throws -> UserListRecord {
        guard let uid = userId else { throw URLError(.userAuthenticationRequired) }
        let shareCode = "LST-\(String(UUID().uuidString.prefix(6)).uppercased())"
        let body: [String: Any] = [
            "user_id": uid,
            "name": name,
            "description": description,
            "is_public": true,
            "share_code": shareCode
        ]
        let req = try makeRequest(
            path: "/rest/v1/user_lists",
            method: "POST",
            body: body,
            prefer: "return=representation"
        )
        let (obj, _) = try await executeJSON(req)
        if let arr = obj as? [[String: Any]], let row = arr.first {
            return UserListRecord(
                id: row["id"] as? String ?? UUID().uuidString,
                userId: uid,
                name: row["name"] as? String ?? name,
                description: row["description"] as? String ?? description,
                isPublic: row["is_public"] as? Bool ?? true,
                shareCode: row["share_code"] as? String ?? shareCode,
                itemCount: 0
            )
        }
        return UserListRecord(id: UUID().uuidString, userId: uid, name: name, description: description, isPublic: true, shareCode: shareCode)
    }

    /**
     * Elimina permanentemente una lista personalizada del usuario en Supabase.
     *
     * @param listId Identificador único de la lista a borrar.
     * @throws Error de red si falla la petición DELETE.
     */
    func deleteUserList(listId: String) async throws {
        let req = try makeRequest(path: "/rest/v1/user_lists?id=eq.\(listId)", method: "DELETE")
        _ = try await executeJSON(req)
    }

    /**
     * Obtiene todos los elementos multimedia contenidos dentro de una lista personalizada.
     *
     * @param listId Identificador de la lista en Supabase.
     * @return Arreglo de MediaItem incluidos en dicha lista.
     * @throws Error de red si falla la consulta HTTP.
     */
    func getListItems(listId: String) async throws -> [MediaItem] {
        let req = try makeRequest(path: "/rest/v1/list_items?list_id=eq.\(listId)&select=*")
        let (obj, http) = try await executeJSON(req)
        guard (200..<300).contains(http.statusCode), let arr = obj as? [[String: Any]] else { return [] }
        return arr.map { row in
            MediaItem(
                id: row["media_id"] as? String ?? "",
                title: row["title"] as? String ?? "",
                type: row["media_type"] as? String ?? "movie",
                posterUrl: row["poster_url"] as? String,
                year: row["year"] as? String,
                rating: row["rating"] as? String
            )
        }
    }

    /**
     * Añade una película o serie a una lista personalizada en la tabla list_items de Supabase.
     *
     * @param listId Identificador de la lista destino.
     * @param item Elemento MediaItem a insertar en la lista.
     * @throws Error de red si falla el guardado en Supabase.
     */
    func addMediaToList(listId: String, item: MediaItem) async throws {
        let body: [String: Any] = [
            "list_id": listId,
            "media_id": item.id,
            "title": item.title,
            "media_type": item.type,
            "poster_url": item.posterUrl ?? "",
            "year": item.year ?? "",
            "rating": item.rating ?? ""
        ]
        let req = try makeRequest(
            path: "/rest/v1/list_items",
            method: "POST",
            body: body,
            prefer: "resolution=merge-duplicates"
        )
        _ = try await executeJSON(req)
    }

    /**
     * Elimina un título concreto de una lista personalizada en Supabase.
     *
     * @param listId Identificador de la lista origen.
     * @param mediaId Identificador del título multimedia a quitar.
     * @throws Error de red si falla la petición DELETE.
     */
    func removeMediaFromList(listId: String, mediaId: String) async throws {
        let req = try makeRequest(
            path: "/rest/v1/list_items?list_id=eq.\(listId)&media_id=eq.\(mediaId)",
            method: "DELETE"
        )
        _ = try await executeJSON(req)
    }

    /**
     * Busca una lista pública compartida por otro usuario mediante su código compartible (share_code).
     *
     * @param codeOrId Código compartible introducido por el usuario (por ejemplo, "LST-1A2B3C").
     * @return Registro UserListRecord encontrado, o nil si no existe ninguna coincidencia.
     * @throws Error de red si falla la consulta HTTP.
     */
    func getSharedList(codeOrId: String) async throws -> UserListRecord? {
        let clean = codeOrId.trimmingCharacters(in: .whitespacesAndNewlines)
        let req = try makeRequest(path: "/rest/v1/user_lists?share_code=eq.\(clean)&select=*")
        let (obj, http) = try await executeJSON(req)
        guard (200..<300).contains(http.statusCode), let arr = obj as? [[String: Any]], let row = arr.first else {
            return nil
        }
        return UserListRecord(
            id: row["id"] as? String ?? "",
            userId: row["user_id"] as? String ?? "",
            name: row["name"] as? String ?? "Lista",
            description: row["description"] as? String ?? "",
            isPublic: row["is_public"] as? Bool ?? true,
            shareCode: row["share_code"] as? String ?? clean,
            itemCount: row["item_count"] as? Int ?? 0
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
            filters.append("imdb_id=eq.\(imdbId)")
        } else if let tmdbId {
            filters.append("tmdb_id=eq.\(tmdbId)")
        } else {
            return []
        }
        if let season { filters.append("season=eq.\(season)") }
        if let episode { filters.append("episode=eq.\(episode)") }

        let query = filters.joined(separator: "&")
        let req = try makeRequest(path: "/rest/v1/custom_streams?\(query)&select=*")
        let (obj, http) = try await executeJSON(req)
        guard (200..<300).contains(http.statusCode), let arr = obj as? [[String: Any]] else { return [] }
        return arr.compactMap { row in
            guard let streamUrl = row["stream_url"] as? String, !streamUrl.isEmpty else { return nil }
            return CustomStreamRecord(
                id: (row["id"] as? NSNumber)?.int64Value ?? 0,
                imdbId: row["imdb_id"] as? String ?? "",
                tmdbId: row["tmdb_id"] as? Int,
                mediaType: row["media_type"] as? String ?? mediaType,
                season: row["season"] as? Int,
                episode: row["episode"] as? Int,
                title: row["title"] as? String ?? "",
                streamUrl: streamUrl,
                serverName: row["server_name"] as? String ?? "Servidor Propio",
                quality: row["quality"] as? String ?? "HD",
                language: row["language"] as? String ?? "Español",
                active: row["active"] as? Bool ?? true
            )
        }
    }

    /**
     * Busca automáticamente un stream privado para el siguiente episodio (misma temporada +1 o inicio de siguiente temporada).
     *
     * @param imdbId Identificador IMDb opcional de la serie.
     * @param tmdbId Identificador TMDB opcional de la serie.
     * @param currentSeason Temporada actual en reproducción.
     * @param currentEpisode Episodio actual en reproducción.
     * @return Primer CustomStreamRecord disponible para el siguiente episodio, o nil si no existe.
     * @throws Error de red si falla la consulta a Supabase.
     */
    func getNextEpisodeCustomStream(
        imdbId: String?,
        tmdbId: Int?,
        currentSeason: Int,
        currentEpisode: Int
    ) async throws -> CustomStreamRecord? {
        let sameSeason = try await getCustomStreams(
            imdbId: imdbId,
            tmdbId: tmdbId,
            mediaType: "serie",
            season: currentSeason,
            episode: currentEpisode + 1
        )
        if let first = sameSeason.first { return first }

        let nextSeason = try await getCustomStreams(
            imdbId: imdbId,
            tmdbId: tmdbId,
            mediaType: "serie",
            season: currentSeason + 1,
            episode: 1
        )
        return nextSeason.first
    }
}
