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

    /**
     * Obtiene (y crea si no existe) el directorio local `StreamCastDownloads` dentro de Documents para almacenar archivos descargados.
     *
     * @return URL local del directorio de descargas de la aplicación.
     */
    private var downloadsDirectory: URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("StreamCastDownloads", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    /**
     * Inicializa el gestor singleton de descargas y sincroniza el listado con los archivos presentes en disco.
     */
    private override init() {
        super.init()
        refreshDownloads()
    }

    /**
     * Recarga el listado de descargas desde almacenamiento local y elimina registros completados cuyo archivo ya no exista.
     */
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

    /**
     * Consulta los bytes libres disponibles en el sistema de archivos del dispositivo iOS/iPadOS.
     *
     * @return Espacio libre disponible expresado en bytes (0 si no se pudo determinar).
     */
    func availableStorageBytes() -> Int64 {
        let attrs = try? fileManager.attributesOfFileSystem(forPath: NSHomeDirectory())
        return (attrs?[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
    }

    /**
     * Obtiene la URL local de un archivo descargado si su estado es completado y existe físicamente en disco.
     *
     * @param item Elemento DownloadItem del cual se desea obtener la ruta local.
     * @return URL del archivo local si existe y está completado; nil en caso contrario.
     */
    func localFileURL(for item: DownloadItem) -> URL? {
        guard item.status == .completed, let fileName = item.localFileName else { return nil }
        let url = downloadsDirectory.appendingPathComponent(fileName)
        return fileManager.fileExists(atPath: url.path) ? url : nil
    }

    /**
     * Comprueba si un título ya se encuentra descargado y listo para reproducirse sin conexión.
     *
     * @param mediaId Identificador del contenido multimedia.
     * @return Instancia DownloadItem completada y verificada en disco, o nil si no está descargada.
     */
    func isDownloaded(mediaId: String) -> DownloadItem? {
        downloads.first { $0.mediaId == mediaId && $0.status == .completed && localFileURL(for: $0) != nil }
    }

    /**
     * Valida límites de cuota y espacio libre e inicia una descarga HTTP en segundo plano de sesión.
     *
     * @param mediaId Identificador del título multimedia.
     * @param title Título visible de la descarga.
     * @param subtext Texto secundario (calidad e idioma).
     * @param posterUrl URL del póster para mostrar en la vista de descargas.
     * @param videoUrl URL HTTP/HTTPS directa del archivo de vídeo a descargar.
     * @param type Tipo de medio ("MOVIE" o "SERIE").
     * @return Result indicando éxito al encolar la descarga o un Error descriptivo si falló la validación.
     */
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

    /**
     * Cancela una descarga activa si procede, borra el archivo local del disco y elimina su registro persistido.
     *
     * @param item Elemento DownloadItem a eliminar.
     */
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

    /**
     * Formatea una cantidad de bytes en una cadena legible para el usuario (MB, GB, etc.).
     *
     * @param bytes Número de bytes a formatear.
     * @return Cadena formateada según estilo de archivo del sistema (por ejemplo, "4,52 GB").
     */
    static func formatBytes(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

extension DownloadManager: URLSessionDownloadDelegate {
    /**
     * Delegado de URLSession invocado periódicamente al recibir datos para actualizar el progreso de descarga.
     *
     * @param session Instancia de URLSession que gestiona la transferencia.
     * @param downloadTask Tarea de descarga en curso.
     * @param bytesWritten Bytes escritos en el último paquete recibido.
     * @param totalBytesWritten Total acumulado de bytes descargados hasta el momento.
     * @param totalBytesExpectedToWrite Tamaño total esperado del archivo en bytes.
     */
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

    /**
     * Delegado de URLSession invocado al completarse la descarga para mover el archivo temporal al directorio definitivo.
     *
     * @param session Instancia de URLSession que completó la descarga.
     * @param downloadTask Tarea de descarga finalizada.
     * @param location Ruta temporal donde el sistema guardó el archivo descargado.
     */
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

    /**
     * Delegado de URLSession invocado al terminar la tarea con error para marcar la descarga como fallida.
     *
     * @param session Instancia de URLSession asociada.
     * @param task Tarea finalizada.
     * @param error Error ocurrido durante la descarga, o nil si finalizó sin errores.
     */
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
