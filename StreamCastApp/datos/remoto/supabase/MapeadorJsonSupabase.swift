import Foundation

/// Registro de progreso de reproducción correspondiente a la tabla continue_watching de Supabase.
struct RegistroContinuarViendo: Identifiable, Codable, Hashable {
    var id: Int64 = 0
    var idMedio: String
    var titulo: String
    var urlPoster: String
    var urlVideo: String
    var tipoMedio: String
    var posicionActualMs: Int64
    var duracionMs: Int64
    var minutoActual: Int
    var temporada: Int?
    var episodio: Int?
    var marcaTiempoUltimoVisto: Int64
}

/// Registro de lista personalizada correspondiente a la tabla user_lists de Supabase.
struct RegistroListaUsuario: Identifiable, Codable, Hashable {
    var id: String
    var idUsuario: String
    var nombre: String
    var descripcion: String
    var esPublica: Bool
    var codigoCompartir: String
    var cantidadElementos: Int = 0
}

/// Registro de stream privado correspondiente a la tabla custom_streams de Supabase.
struct RegistroStreamPropio: Identifiable, Codable, Hashable {
    var id: Int64
    var idImdb: String
    var idTmdb: Int?
    var tipoMedio: String
    var temporada: Int?
    var episodio: Int?
    var titulo: String
    var urlStream: String
    var nombreServidor: String
    var calidad: String
    var idioma: String
    var activo: Bool
}

extension RegistroStreamPropio {
    /**
     * Convierte este registro de `custom_streams` en una opción reproducible [OpcionStream].
     */
    func aOpcionStream() -> OpcionStream {
        OpcionStream(
            nombreServidor: nombreServidor,
            descripcion: titulo.isEmpty ? "Servidor privado Cineteca" : titulo,
            calidad: calidad,
            urlVideo: urlStream,
            esRealDebrid: false,
            nombreAddon: "Servidor Propio",
            etiquetaIdioma: idioma
        )
    }
}

/// Utilidades puras de mapeo entre diccionarios JSON de Supabase y los modelos de dominio de Cineteca.
enum MapeadorJsonSupabase {
    /**
     * Convierte una lista de registros RegistroStreamPropio de Supabase en opciones reproducibles OpcionStream.
     *
     * @param registros Arreglo de RegistroStreamPropio activos obtenidos de custom_streams.
     * @return Arreglo de OpcionStream listos para reproducción directa o selector de fuentes.
     */
    static func mapearStreamsPropios(_ registros: [RegistroStreamPropio]) -> [OpcionStream] {
        registros.map { $0.aOpcionStream() }
    }
}
