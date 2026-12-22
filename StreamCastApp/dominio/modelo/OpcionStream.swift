import Foundation

/// Representa una fuente de vídeo reproducible obtenida de servidores propios o addons Stremio.
struct OpcionStream: Identifiable, Hashable {
    let id = UUID()
    var nombreServidor: String
    var descripcion: String
    var calidad: String
    var urlVideo: String
    var esRealDebrid: Bool = false
    var nombreAddon: String = "Stremio"
    var etiquetaIdioma: String = ""
    var tamanoArchivo: String = ""
    var hashInfo: String = ""
}
