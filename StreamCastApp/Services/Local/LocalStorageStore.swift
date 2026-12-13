import Foundation

final class LocalStorageStore {
    static let shared = LocalStorageStore()

    private let defaults = UserDefaults.standard
    private let mediaKey = "streamcast_local_media_entities_v1"
    private let downloadsKey = "streamcast_downloads_v1"

    private init() {}

    // MARK: - Media Entities (Continuar viendo / Vistos / Guardados)
    func loadMediaEntities() -> [String: LocalMediaEntity] {
        guard let data = defaults.data(forKey: mediaKey),
              let dict = try? JSONDecoder().decode([String: LocalMediaEntity].self, from: data) else {
            return [:]
        }
        return dict
    }

    func saveMediaEntities(_ dict: [String: LocalMediaEntity]) {
        if let data = try? JSONEncoder().encode(dict) {
            defaults.set(data, forKey: mediaKey)
        }
    }

    func getMedia(byId id: String) -> LocalMediaEntity? {
        loadMediaEntities()[id]
    }

    func upsertMedia(_ entity: LocalMediaEntity) {
        var dict = loadMediaEntities()
        dict[entity.mediaId] = entity
        saveMediaEntities(dict)
    }

    func getContinueWatchingList() -> [LocalMediaEntity] {
        loadMediaEntities().values
            .filter { !$0.isWatched && ($0.currentPositionMs > 5000 || $0.currentMinute > 0) }
            .sorted { $0.lastWatchedTimestamp > $1.lastWatchedTimestamp }
    }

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
    func loadDownloads() -> [DownloadItem] {
        guard let data = defaults.data(forKey: downloadsKey),
              let items = try? JSONDecoder().decode([DownloadItem].self, from: data) else {
            return []
        }
        return items
    }

    func saveDownloads(_ items: [DownloadItem]) {
        if let data = try? JSONEncoder().encode(items) {
            defaults.set(data, forKey: downloadsKey)
        }
    }
}
