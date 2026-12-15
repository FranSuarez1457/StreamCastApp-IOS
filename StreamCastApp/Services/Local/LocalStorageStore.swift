import Foundation

final class LocalStorageStore {
    static let shared = LocalStorageStore()

    private let defaults = UserDefaults.standard
    private let mediaKey = "streamcast_local_media_entities_v1"
    private let downloadsKey = "streamcast_downloads_v1"

    /**
     * Inicializador privado para garantizar el acceso mediante el singleton LocalStorageStore.shared.
     */
    private init() {}

    // MARK: - Media Entities (Continuar viendo / Vistos / Guardados)
    /**
     * Recupera desde UserDefaults el diccionario completo de entidades multimedia locales decodificadas desde JSON.
     *
     * @return Diccionario indexado por mediaId con los registros LocalMediaEntity guardados.
     */
    func loadMediaEntities() -> [String: LocalMediaEntity] {
        guard let data = defaults.data(forKey: mediaKey),
              let dict = try? JSONDecoder().decode([String: LocalMediaEntity].self, from: data) else {
            return [:]
        }
        return dict
    }

    /**
     * Serializa a JSON y persiste en UserDefaults el diccionario completo de entidades multimedia locales.
     *
     * @param dict Diccionario de entidades LocalMediaEntity indexado por mediaId.
     */
    func saveMediaEntities(_ dict: [String: LocalMediaEntity]) {
        if let data = try? JSONEncoder().encode(dict) {
            defaults.set(data, forKey: mediaKey)
        }
    }

    /**
     * Obtiene el registro local de un medio concreto a partir de su identificador.
     *
     * @param id Identificador mediaId del contenido multimedia.
     * @return Entidad LocalMediaEntity encontrada, o nil si no existe registro local.
     */
    func getMedia(byId id: String) -> LocalMediaEntity? {
        loadMediaEntities()[id]
    }

    /**
     * Inserta o actualiza una entidad multimedia local dentro del almacenamiento persistente.
     *
     * @param entity Entidad LocalMediaEntity a guardar o sobreescribir.
     */
    func upsertMedia(_ entity: LocalMediaEntity) {
        var dict = loadMediaEntities()
        dict[entity.mediaId] = entity
        saveMediaEntities(dict)
    }

    /**
     * Devuelve la lista de títulos elegibles para "Continuar viendo" ordenados por última reproducción.
     *
     * @return Arreglo de LocalMediaEntity no vistos con progreso mayor a 5 segundos o 1 minuto.
     */
    func getContinueWatchingList() -> [LocalMediaEntity] {
        loadMediaEntities().values
            .filter { !$0.isWatched && ($0.currentPositionMs > 5000 || $0.currentMinute > 0) }
            .sorted { $0.lastWatchedTimestamp > $1.lastWatchedTimestamp }
    }

    /**
     * Restablece a cero la posición guardada de un título para retirarlo de la fila "Continuar viendo".
     *
     * @param mediaId Identificador del contenido multimedia a limpiar.
     */
    func removeFromContinueWatching(mediaId: String) {
        var dict = loadMediaEntities()
        if var existing = dict[mediaId] {
            existing.currentPositionMs = 0
            existing.currentMinute = 0
            dict[mediaId] = existing
            saveMediaEntities(dict)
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
