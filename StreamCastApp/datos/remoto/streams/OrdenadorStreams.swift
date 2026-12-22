import Foundation

/// Evaluador y ordenador de fuentes de vídeo según servidor propio, Real-Debrid, idioma español y calidad.
enum OrdenadorStreams {
    /**
     * Calcula una puntuación numérica para priorizar las mejores fuentes disponibles.
     *
     * @param stream Opción OpcionStream a evaluar.
     * @return Puntuación entera acumulada usada para ordenar la lista de fuentes.
     */
    static func puntuarStream(_ stream: OpcionStream) -> Int {
        var puntuacion = 0
        if stream.nombreAddon == "Servidor Propio" { puntuacion += 5000 }
        if stream.esRealDebrid { puntuacion += 2000 }
        if stream.etiquetaIdioma.contains("Castellano") || stream.etiquetaIdioma.contains("Dual") { puntuacion += 1000 }
        if stream.etiquetaIdioma.contains("Latino") { puntuacion += 600 }
        if stream.nombreAddon == "Peerflix" { puntuacion += 300 }
        if stream.calidad.contains("4K") { puntuacion += 200 }
        else if stream.calidad.contains("1080p") { puntuacion += 150 }
        else if stream.calidad.contains("720p") { puntuacion += 100 }
        return puntuacion
    }

    /**
     * Ordena un listado de opciones de stream de mayor a menor puntuación de calidad e idioma.
     *
     * @param streams Arreglo original de OpcionStream sin ordenar.
     * @return Arreglo ordenado colocando las fuentes más recomendadas al inicio.
     */
    static func ordenar(_ streams: [OpcionStream]) -> [OpcionStream] {
        streams.sorted { puntuarStream($0) > puntuarStream($1) }
    }
}
