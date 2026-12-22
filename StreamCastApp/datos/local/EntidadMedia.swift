import Foundation

/// Alias de compatibilidad hacia EntidadMedia.
typealias EntidadMultimediaLocal = EntidadMedia

/// Registro local por cuenta que almacena el progreso de reproducción y metadatos de Continuar viendo.
struct EntidadMedia: Identifiable, Codable, Hashable {
    var id: String { idMedio }
    var idMedio: String
    var tipo: String?
    var titulo: String?
    var urlPoster: String?
    var urlVideo: String?
    var posicionActualMs: Int64 = 0
    var duracionMs: Int64 = 0
    var minutoActual: Int = 0
    var temporada: Int? = nil
    var episodio: Int? = nil
    var estaVisto: Bool = false
    var estaGuardado: Bool = false
    var marcaTiempoUltimoVisto: Int64 = Int64(Date().timeIntervalSince1970 * 1000)

    /// Claves JSON compatibles con las entidades ya persistidas en UserDefaults.
    private enum CodingKeys: String, CodingKey {
        case idMedio = "mediaId"
        case tipo = "type"
        case titulo = "title"
        case urlPoster = "posterUrl"
        case urlVideo = "videoUrl"
        case posicionActualMs = "currentPositionMs"
        case duracionMs = "durationMs"
        case minutoActual = "currentMinute"
        case temporada = "season"
        case episodio = "episode"
        case estaVisto = "isWatched"
        case estaGuardado = "isSaved"
        case marcaTiempoUltimoVisto = "lastWatchedTimestamp"
    }

    /**
     * Calcula la fracción completada de reproducción acotada entre 0.0 y 1.0 a partir de posición y duración.
     *
     * @return Fracción de progreso del vídeo (0.0 si la duración no es válida).
     */
    var fraccionProgreso: Double {
        guard duracionMs > 0 else { return 0 }
        return min(1.0, max(0.0, Double(posicionActualMs) / Double(duracionMs)))
    }

    /**
     * Genera el texto legible con los minutos restantes de visualización para las tarjetas de Continuar viendo.
     *
     * @return Cadena formateada (por ejemplo, "12 min restantes" o "< 1 min"), o vacía si no aplica.
     */
    var textoMinutosRestantes: String {
        guard duracionMs > posicionActualMs else { return "" }
        let minutosRestantes = Int((duracionMs - posicionActualMs) / 60_000)
        return minutosRestantes > 0
            ? GestorIdioma.textoSincrono("minutos_restantes_plural", Int64(minutosRestantes))
            : GestorIdioma.textoSincrono("< 1 min")
    }

    /**
     * Indica si la entidad representa el siguiente episodio en cola de una serie
     * (sin progreso iniciado todavía, pero con temporada y episodio válidos).
     */
    var esSiguienteEpisodioEnCola: Bool {
        ElementoMedia.normalizarTipoMedio(tipo) == "serie"
            && (temporada ?? 0) > 0
            && (episodio ?? 0) > 0
            && posicionActualMs <= 5_000
            && minutoActual == 0
    }

    /**
     * Indica si el registro debe mostrarse en la fila «Continuar viendo».
     */
    var esElegibleContinuarViendo: Bool {
        !estaVisto && (posicionActualMs > 5_000 || minutoActual > 0 || esSiguienteEpisodioEnCola)
    }

    /**
     * Devuelve el subtítulo mostrado bajo la tarjeta de «Continuar viendo», incluyendo
     * «Siguiente: T1 · E2» cuando el capítulo aún no se ha empezado.
     */
    var textoSubtituloContinuarViendo: String {
        if esSiguienteEpisodioEnCola, let temp = temporada, let ep = episodio {
            return GestorIdioma.textoSincrono("siguiente_episodio_formato", Int64(temp), Int64(ep))
        }
        let restantes = textoMinutosRestantes
        if ElementoMedia.normalizarTipoMedio(tipo) == "serie",
           let temp = temporada, temp > 0,
           let ep = episodio, ep > 0,
           !restantes.isEmpty {
            return GestorIdioma.textoSincrono("episodio_minutos_restantes_formato", Int64(temp), Int64(ep), restantes)
        }
        return restantes
    }
}
