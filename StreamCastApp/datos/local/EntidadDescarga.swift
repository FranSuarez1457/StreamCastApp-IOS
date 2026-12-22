import Foundation

/// Estado actual de una descarga de vídeo almacenada en el dispositivo.
enum EstadoDescarga: Int, Codable {
    case descargando = 0
    case completada = 1
    case fallida = 2
    case pausada = 3
}

/// Alias de compatibilidad hacia EntidadDescarga.
typealias ElementoDescarga = EntidadDescarga

/// Modelo de metadatos y progreso de un archivo de vídeo descargado offline.
struct EntidadDescarga: Identifiable, Codable, Hashable {
    var id: Int64 { idDescarga }
    let idDescarga: Int64
    let idMedio: String
    let titulo: String
    var subtexto: String?
    var urlPoster: String?
    let urlVideo: String
    var nombreArchivoLocal: String?
    var bytesTotales: Int64 = 0
    var bytesDescargados: Int64 = 0
    var estado: EstadoDescarga = .descargando
    var creadoEn: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    var tipo: String = "MOVIE"

    /// Claves JSON compatibles con descargas previamente guardadas en UserDefaults.
    private enum CodingKeys: String, CodingKey {
        case idDescarga = "downloadId"
        case idMedio = "mediaId"
        case titulo = "title"
        case subtexto = "subtext"
        case urlPoster = "posterUrl"
        case urlVideo = "videoUrl"
        case nombreArchivoLocal = "localFileName"
        case bytesTotales = "totalBytes"
        case bytesDescargados = "downloadedBytes"
        case estado = "status"
        case creadoEn = "createdAt"
        case tipo = "type"
    }

    /**
     * Calcula la fracción completada de la descarga acotada entre 0.0 y 1.0.
     *
     * @return Fracción decimal de progreso (0.0 si aún se desconoce el tamaño total).
     */
    var fraccionProgreso: Double {
        guard bytesTotales > 0 else { return 0 }
        return min(1.0, max(0.0, Double(bytesDescargados) / Double(bytesTotales)))
    }
}
