import Foundation

enum DownloadStatus: Int, Codable {
    case downloading = 0
    case completed = 1
    case failed = 2
    case paused = 3
}

struct DownloadItem: Identifiable, Codable, Hashable {
    var id: Int64 { downloadId }
    let downloadId: Int64
    let mediaId: String
    let title: String
    var subtext: String?
    var posterUrl: String?
    let videoUrl: String
    var localFileName: String?
    var totalBytes: Int64 = 0
    var downloadedBytes: Int64 = 0
    var status: DownloadStatus = .downloading
    var createdAt: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    var type: String = "MOVIE"

    /**
     * Calcula la fracción completada de la descarga acotada entre 0.0 y 1.0.
     *
     * @return Fracción decimal de progreso (0.0 si aún se desconoce el tamaño total).
     */
    var progressFraction: Double {
        guard totalBytes > 0 else { return 0 }
        return min(1.0, max(0.0, Double(downloadedBytes) / Double(totalBytes)))
    }
}
