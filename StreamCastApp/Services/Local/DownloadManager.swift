import Foundation

@MainActor
final class DownloadManager: NSObject, ObservableObject {
    static let shared = DownloadManager()

    @Published private(set) var downloads: [DownloadItem] = []

    private let store = LocalStorageStore.shared
    private let fileManager = FileManager.default
    private var activeTasks: [Int64: URLSessionDownloadTask] = [:]
    private lazy var urlSession: URLSession = {
        let config = URLSessionConfiguration.default
        return URLSession(configuration: config, delegate: self, delegateQueue: nil)
    }()

    private var downloadsDirectory: URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("StreamCastDownloads", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    private override init() {
        super.init()
        refreshDownloads()
    }

    func refreshDownloads() {
        var loaded = store.loadDownloads()
        // Limpiar descargas completadas cuyo archivo ya no existe
        loaded.removeAll { item in
            if item.status == .completed, let name = item.localFileName {
                let path = downloadsDirectory.appendingPathComponent(name).path
                return !fileManager.fileExists(atPath: path)
            }
            return false
        }
        store.saveDownloads(loaded)
        self.downloads = loaded.sorted { $0.createdAt > $1.createdAt }
    }

    func availableStorageBytes() -> Int64 {
        let attrs = try? fileManager.attributesOfFileSystem(forPath: NSHomeDirectory())
        return (attrs?[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
    }

    func localFileURL(for item: DownloadItem) -> URL? {
        guard item.status == .completed, let fileName = item.localFileName else { return nil }
        let url = downloadsDirectory.appendingPathComponent(fileName)
        return fileManager.fileExists(atPath: url.path) ? url : nil
    }

    func isDownloaded(mediaId: String) -> DownloadItem? {
        downloads.first { $0.mediaId == mediaId && $0.status == .completed && localFileURL(for: $0) != nil }
    }

    func startDownload(
        mediaId: String,
        title: String,
        subtext: String?,
        posterUrl: String?,
        videoUrl: String,
        type: String = "MOVIE"
    ) -> Result<Void, Error> {
        if downloads.count >= Constants.maxActiveDownloads {
            return .failure(NSError(domain: "DownloadManager", code: 1, userInfo: [NSLocalizedDescriptionKey: "Límite de \(Constants.maxActiveDownloads) descargas alcanzado."]))
        }
        if availableStorageBytes() < Constants.minRequiredFreeBytes {
            return .failure(NSError(domain: "DownloadManager", code: 2, userInfo: [NSLocalizedDescriptionKey: "Espacio insuficiente en el dispositivo (mínimo 1.5 GB)."]))
        }
        guard let url = URL(string: videoUrl) else {
            return .failure(NSError(domain: "DownloadManager", code: 3, userInfo: [NSLocalizedDescriptionKey: "URL de descarga inválida."]))
        }

        let downloadId = Int64(Date().timeIntervalSince1970 * 1000)
        let ext = url.pathExtension.isEmpty ? "mp4" : url.pathExtension
        let fileName = "media_\(mediaId)_\(downloadId).\(ext)"

        let item = DownloadItem(
            downloadId: downloadId,
            mediaId: mediaId,
            title: title,
            subtext: subtext,
            posterUrl: posterUrl,
            videoUrl: videoUrl,
            localFileName: fileName,
            status: .downloading,
            type: type
        )

        downloads.insert(item, at: 0)
        store.saveDownloads(downloads)

        let task = urlSession.downloadTask(with: url)
        task.taskDescription = "\(downloadId)"
        activeTasks[downloadId] = task
        task.resume()
        return .success(())
    }

    func deleteDownload(_ item: DownloadItem) {
        if let task = activeTasks.removeValue(forKey: item.downloadId) {
            task.cancel()
        }
        if let fileName = item.localFileName {
            let url = downloadsDirectory.appendingPathComponent(fileName)
            try? fileManager.removeItem(at: url)
        }
        downloads.removeAll { $0.downloadId == item.downloadId }
        store.saveDownloads(downloads)
    }

    static func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

extension DownloadManager: URLSessionDownloadDelegate {
    nonisolated func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard let idStr = downloadTask.taskDescription, let downloadId = Int64(idStr) else { return }
        Task { @MainActor in
            guard let idx = self.downloads.firstIndex(where: { $0.downloadId == downloadId }) else { return }
            self.downloads[idx].downloadedBytes = totalBytesWritten
            if totalBytesExpectedToWrite > 0 {
                self.downloads[idx].totalBytes = totalBytesExpectedToWrite
            }
        }
    }

    nonisolated func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        guard let idStr = downloadTask.taskDescription, let downloadId = Int64(idStr) else { return }
        let tempCopy = FileManager.default.temporaryDirectory.appendingPathComponent("dl_\(downloadId)")
        try? FileManager.default.removeItem(at: tempCopy)
        try? FileManager.default.moveItem(at: location, to: tempCopy)

        Task { @MainActor in
            guard let idx = self.downloads.firstIndex(where: { $0.downloadId == downloadId }),
                  let fileName = self.downloads[idx].localFileName else { return }
            let dest = self.downloadsDirectory.appendingPathComponent(fileName)
            try? FileManager.default.removeItem(at: dest)
            do {
                try FileManager.default.moveItem(at: tempCopy, to: dest)
                self.downloads[idx].status = .completed
            } catch {
                self.downloads[idx].status = .failed
            }
            self.activeTasks.removeValue(forKey: downloadId)
            self.store.saveDownloads(self.downloads)
        }
    }

    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error, let idStr = task.taskDescription, let downloadId = Int64(idStr) else { return }
        if (error as NSError).code == NSURLErrorCancelled { return }
        Task { @MainActor in
            if let idx = self.downloads.firstIndex(where: { $0.downloadId == downloadId }) {
                self.downloads[idx].status = .failed
                self.store.saveDownloads(self.downloads)
            }
            self.activeTasks.removeValue(forKey: downloadId)
        }
    }
}
