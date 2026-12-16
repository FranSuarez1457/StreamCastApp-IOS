import Foundation

final class LocalStorageStore {
    static let shared = LocalStorageStore()

    private let defaults = UserDefaults.standard
    private let legacyGlobalMediaKey = "streamcast_local_media_entities_v1"
    private let scopedMediaKeyPrefix = "streamcast_local_media_entities_v2_"
    private let downloadsKey = "streamcast_downloads_v1"

    /**
     * Inicializador privado que limpia la caché global heredada (v1) para asegurar que "Continuar viendo" quede ligado exclusivamente a cada cuenta.
     */
    private init() {
        if defaults.object(forKey: legacyGlobalMediaKey) != nil {
            defaults.removeObject(forKey: legacyGlobalMediaKey)
        }
    }

    /**
     * Devuelve la clave de UserDefaults correspondiente a la cuenta activa, o nil si no hay usuario autenticado.
     *
     * @param userId Identificador de usuario explícito; si es nil se consulta el userId guardado de la sesión actual.
     * @return Clave namespaced por usuario o nil si no existe sesión activa.
     */
    private func resolvedMediaKey(for userId: String? = nil) -> String? {
        let uid = (userId ?? defaults.string(forKey: "sb_user_id"))?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let uid, !uid.isEmpty else { return nil }
        return "\(scopedMediaKeyPrefix)\(uid)"
    }

    // MARK: - Media Entities (Continuar viendo / Progreso por cuenta)
    /**
     * Recupera desde UserDefaults el diccionario de entidades multimedia locales pertenecientes únicamente a la cuenta indicada.
     *
     * @param userId Identificador de usuario opcional (por defecto usa la sesión activa).
     * @return Diccionario indexado por mediaId con los registros LocalMediaEntity de esa cuenta, o vacío si no hay sesión.
     */
    func loadMediaEntities(for userId: String? = nil) -> [String: LocalMediaEntity] {
        guard let key = resolvedMediaKey(for: userId),
              let data = defaults.data(forKey: key),
              let dict = try? JSONDecoder().decode([String: LocalMediaEntity].self, from: data) else {
            return [:]
        }
        return dict
    }

    /**
     * Serializa a JSON y persiste en UserDefaults el diccionario de entidades multimedia locales bajo la clave exclusiva de la cuenta.
     *
     * @param dict Diccionario de entidades LocalMediaEntity indexado por mediaId.
     * @param userId Identificador de usuario opcional (por defecto usa la sesión activa).
     */
    func saveMediaEntities(_ dict: [String: LocalMediaEntity], for userId: String? = nil) {
        guard let key = resolvedMediaKey(for: userId) else { return }
        if let data = try? JSONEncoder().encode(dict) {
            defaults.set(data, forKey: key)
        }
    }

    /**
     * Elimina por completo la caché local de progreso de reproducción para una cuenta concreta.
     *
     * @param userId Identificador de usuario cuya caché local se desea vaciar.
     */
    func clearMediaEntities(for userId: String) {
        let clean = userId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        defaults.removeObject(forKey: "\(scopedMediaKeyPrefix)\(clean)")
    }

    /**
     * Obtiene el registro local de un medio concreto perteneciente a la cuenta activa.
     *
     * @param id Identificador mediaId del contenido multimedia.
     * @param userId Identificador de usuario opcional (por defecto usa la sesión activa).
     * @return Entidad LocalMediaEntity encontrada, o nil si no existe registro local para esa cuenta.
     */
    func getMedia(byId id: String, for userId: String? = nil) -> LocalMediaEntity? {
        loadMediaEntities(for: userId)[id]
    }

    /**
     * Inserta o actualiza una entidad multimedia local dentro del almacenamiento exclusivo de la cuenta activa.
     *
     * @param entity Entidad LocalMediaEntity a guardar o sobreescribir.
     * @param userId Identificador de usuario opcional (por defecto usa la sesión activa).
     */
    func upsertMedia(_ entity: LocalMediaEntity, for userId: String? = nil) {
        guard resolvedMediaKey(for: userId) != nil else { return }
        var dict = loadMediaEntities(for: userId)
        dict[entity.mediaId] = entity
        saveMediaEntities(dict, for: userId)
    }

    /**
     * Devuelve la lista de títulos elegibles para "Continuar viendo" de la cuenta activa ordenados por última reproducción.
     *
     * @param userId Identificador de usuario opcional (por defecto usa la sesión activa).
     * @return Arreglo de LocalMediaEntity no vistos con progreso mayor a 5 segundos o 1 minuto.
     */
    func getContinueWatchingList(for userId: String? = nil) -> [LocalMediaEntity] {
        loadMediaEntities(for: userId).values
            .filter { !$0.isWatched && ($0.currentPositionMs > 5000 || $0.currentMinute > 0) }
            .sorted { $0.lastWatchedTimestamp > $1.lastWatchedTimestamp }
    }

    /**
     * Restablece a cero la posición guardada de un título para retirarlo de la fila "Continuar viendo" de la cuenta activa.
     *
     * @param mediaId Identificador del contenido multimedia a limpiar.
     * @param userId Identificador de usuario opcional (por defecto usa la sesión activa).
     */
    func removeFromContinueWatching(mediaId: String, for userId: String? = nil) {
        guard resolvedMediaKey(for: userId) != nil else { return }
        var dict = loadMediaEntities(for: userId)
        if var existing = dict[mediaId] {
            existing.currentPositionMs = 0
            existing.currentMinute = 0
            dict[mediaId] = existing
            saveMediaEntities(dict, for: userId)
        }
    }

    // MARK: - Downloads Metadata
    /**
     * Carga desde UserDefaults el listado de metadatos de descargas locales.
     *
     * @return Arreglo de DownloadItem almacenados, o arreglo vacío si no existen datos.
     */
    func loadDownloads() -> [DownloadItem] {
        guard let data = defaults.data(forKey: downloadsKey),
              let items = try? JSONDecoder().decode([DownloadItem].self, from: data) else {
            return []
        }
        return items
    }

    /**
     * Serializa a JSON y guarda en UserDefaults la lista de metadatos de descargas locales.
     *
     * @param items Arreglo actualizado de DownloadItem a persistir.
     */
    func saveDownloads(_ items: [DownloadItem]) {
        if let data = try? JSONEncoder().encode(items) {
            defaults.set(data, forKey: downloadsKey)
        }
    }
}
