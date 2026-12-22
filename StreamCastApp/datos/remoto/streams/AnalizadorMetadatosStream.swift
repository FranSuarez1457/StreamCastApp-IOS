import Foundation

/// Utilidades puras para analizar metadatos de streams (hashInfo, calidad, idioma y tamaño de archivo).
enum AnalizadorMetadatosStream {
    /**
     * Extrae el identificador hexadecimal hashInfo (btih) contenido dentro de una URL magnet o de stream.
     *
     * @param url Cadena URL de origen.
     * @return Hash alfanumérico extraído, o cadena vacía si no se encuentra "btih:".
     */
    static func extraerHashInfo(desde url: String) -> String {
        let minusculas = url.lowercased()
        guard let rango = minusculas.range(of: "btih:") else { return "" }
        let sufijo = minusculas[rango.upperBound...]
        return String(sufijo.prefix(while: { $0.isLetter || $0.isNumber }))
    }

    /**
     * Detecta la resolución y rango dinámico (4K, 1080p, 720p, 480p, DV, HDR) a partir del texto del stream.
     *
     * @param texto Texto combinado de nombre y descripción del stream.
     * @return Etiqueta normalizada de calidad (por ejemplo, "4K DV", "1080p HDR" o "HD").
     */
    static func detectarCalidad(_ texto: String) -> String {
        let mayusculas = texto.uppercased()
        var calidad = "HD"
        if mayusculas.contains("2160P") || mayusculas.contains("4K") || mayusculas.contains("UHD") { calidad = "4K" }
        else if mayusculas.contains("1080P") { calidad = "1080p" }
        else if mayusculas.contains("720P") { calidad = "720p" }
        else if mayusculas.contains("480P") { calidad = "480p" }

        if mayusculas.contains("DV") || mayusculas.contains("DOLBY VISION") { calidad += " DV" }
        else if mayusculas.contains("HDR") { calidad += " HDR" }
        return calidad
    }

    /**
     * Identifica el idioma o pista de subtítulos principal del stream mediante palabras clave y banderas.
     *
     * @param texto Texto combinado de nombre y descripción del stream.
     * @return Etiqueta legible de idioma ("Dual (ESP / ENG)", "Castellano", "Latino", "VOSE (Subtitulado)" o "Inglés / V.O.").
     */
    static func detectarIdioma(_ texto: String) -> String {
        let minusculas = texto.lowercased()
        let tieneEs = minusculas.contains("castellano") || minusculas.contains("español") || minusculas.contains("spanish") || minusculas.contains("🇪🇸") || minusculas.contains("esp")
        let tieneLat = minusculas.contains("latino") || minusculas.contains("🇲🇽")
        let tieneIng = minusculas.contains("english") || minusculas.contains("eng") || minusculas.contains("🇬🇧") || minusculas.contains("🇺🇸")
        let tieneSub = minusculas.contains("vose") || minusculas.contains("sub")

        if tieneEs && tieneIng { return "Dual (ESP / ENG)" }
        if tieneEs { return "Castellano" }
        if tieneLat { return "Latino" }
        if tieneSub { return "VOSE (Subtitulado)" }
        return "Inglés / V.O."
    }

    /**
     * Extrae el tamaño del archivo (en GB o MB) desde la descripción del stream usando expresiones regulares.
     *
     * @param texto Descripción textual del stream.
     * @return Cadena con el tamaño detectado (por ejemplo, "14.8 GB"), o cadena vacía si no aparece.
     */
    static func extraerTamanoArchivo(_ texto: String) -> String {
        let patron = #"(\d+(?:[.,]\d+)?\s*(?:GB|MB))"#
        if let regex = try? NSRegularExpression(pattern: patron, options: .caseInsensitive),
           let coincidencia = regex.firstMatch(in: texto, range: NSRange(texto.startIndex..., in: texto)),
           let rango = Range(coincidencia.range(at: 1), in: texto) {
            return String(texto[rango])
        }
        return ""
    }
}
