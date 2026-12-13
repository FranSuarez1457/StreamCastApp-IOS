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

    private init() {
        loadLocalSession()
    }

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

    func logout() {
        [Keys.accessToken, Keys.refreshToken, Keys.userId, Keys.userEmail, Keys.userName, Keys.userUsername, Keys.realDebrid].forEach {
            defaults.removeObject(forKey: $0)
        }
        isLoggedIn = false
        currentUser = nil
        realDebridKey = nil
    }

    // MARK: - Helpers HTTP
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

    func removeFavorite(mediaId: String) async throws {
        guard let uid = userId else { return }
        let req = try makeRequest(
            path: "/rest/v1/favorites?user_id=eq.\(uid)&media_id=eq.\(mediaId)",
            method: "DELETE"
        )
        _ = try await executeJSON(req)
    }

    // MARK: - Vistos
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

    func removeWatched(mediaId: String) async throws {
        guard let uid = userId else { return }
        let req = try makeRequest(
            path: "/rest/v1/watched?user_id=eq.\(uid)&media_id=eq.\(mediaId)",
            method: "DELETE"
        )
        _ = try await executeJSON(req)
    }

    private func loadCachedWatched(uid: String) -> [MediaItem] {
        guard let data = defaults.data(forKey: "\(Keys.cachedWatchedPrefix)\(uid)"),
              let items = try? JSONDecoder().decode([MediaItem].self, from: data) else {
            return []
        }
        return items
    }

    private func saveCachedWatched(_ items: [MediaItem], uid: String) {
        if let data = try? JSONEncoder().encode(items) {
            defaults.set(data, forKey: "\(Keys.cachedWatchedPrefix)\(uid)")
        }
    }

    // MARK: - Continuar Viendo
    func getContinueWatching() async throws -> [ContinueWatchingRecord] {
        guard let uid = userId else { return [] }
        let req = try makeRequest(path: "/rest/v1/continue_watching?user_id=eq.\(uid)&order=last_watched_timestamp.desc&select=*")
        let (obj, http) = try await executeJSON(req)
        guard (200..<300).contains(http.statusCode), let arr = obj as? [[String: Any]] else { return [] }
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

    func removeContinueWatching(mediaId: String) async throws {
        guard let uid = userId else { return }
        let req = try makeRequest(
            path: "/rest/v1/continue_watching?user_id=eq.\(uid)&media_id=eq.\(mediaId)",
            method: "DELETE"
        )
        _ = try await executeJSON(req)
    }

    // MARK: - Listas de Usuario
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

    func deleteUserList(listId: String) async throws {
        let req = try makeRequest(path: "/rest/v1/user_lists?id=eq.\(listId)", method: "DELETE")
        _ = try await executeJSON(req)
    }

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

    func removeMediaFromList(listId: String, mediaId: String) async throws {
        let req = try makeRequest(
            path: "/rest/v1/list_items?list_id=eq.\(listId)&media_id=eq.\(mediaId)",
            method: "DELETE"
        )
        _ = try await executeJSON(req)
    }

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
