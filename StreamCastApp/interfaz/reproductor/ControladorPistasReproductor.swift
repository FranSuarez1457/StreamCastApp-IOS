import Foundation
import VLCKitSPM

/// Controlador especializado en leer, autoseleccionar en español y cambiar pistas de audio y subtítulos dentro de VLCMediaPlayer.
@MainActor
final class ControladorPistasReproductor {
    /**
     * Lee las pistas de audio y subtítulos disponibles actualmente en el reproductor VLC.
     *
     * @param reproductor Instancia VLCMediaPlayer activa.
     * @return Tupla con las listas de opciones de audio y subtítulos listas para la UI.
     */
    func cargarPistas(desde reproductor: VLCMediaPlayer) -> (audio: [OpcionPistaReproductor], subtitulos: [OpcionPistaReproductor]) {
        let audioActual = reproductor.currentAudioTrackIndex
        let indicesAudio = reproductor.audioTrackIndexes as? [NSNumber] ?? []
        let nombresAudio = reproductor.audioTrackNames as? [String] ?? []
        let audio = zip(indicesAudio, nombresAudio).compactMap { indiceNum, nombre -> OpcionPistaReproductor? in
            let indice = indiceNum.int32Value
            guard indice >= 0 else { return nil }
            return OpcionPistaReproductor(id: "a_\(indice)", indicePista: indice, nombre: nombre, estaSeleccionada: indice == audioActual)
        }

        let subtituloActual = reproductor.currentVideoSubTitleIndex
        let indicesSub = reproductor.videoSubTitlesIndexes as? [NSNumber] ?? []
        let nombresSub = reproductor.videoSubTitlesNames as? [String] ?? []
        let subtitulos = zip(indicesSub, nombresSub).compactMap { indiceNum, nombre -> OpcionPistaReproductor? in
            let indice = indiceNum.int32Value
            guard indice >= 0 else { return nil }
            return OpcionPistaReproductor(id: "s_\(indice)", indicePista: indice, nombre: nombre, estaSeleccionada: indice == subtituloActual)
        }

        return (audio, subtitulos)
    }

    /**
     * Intenta seleccionar automáticamente una pista de audio en español (priorizando Castellano frente a Latino)
     * cuando el vídeo contiene múltiples pistas de audio.
     *
     * @param reproductor Instancia VLCMediaPlayer activa cuyas pistas ya han sido descubiertas.
     * @return true si ya se evaluaron las pistas disponibles (cambiando o manteniendo español); false si aún no hay pistas cargadas.
     */
    func intentarAutoseleccionarAudioEspanol(en reproductor: VLCMediaPlayer) -> Bool {
        let pistas = cargarPistas(desde: reproductor).audio
        guard !pistas.isEmpty else { return false }
        guard pistas.count > 1 else { return true }

        /**
         * Clasifica la prioridad de una pista de audio en español (2 = Castellano, 1 = Español/Latino, 0 = Otro idioma).
         *
         * @param nombre Nombre visible de la pista reportado por libVLC.
         * @return Nivel de prioridad entera para elegir la mejor pista española.
         */
        func prioridadEspanol(_ nombre: String) -> Int {
            let texto = nombre.lowercased()
            let esLatino = texto.contains("latino") || texto.contains("latam") || texto.contains("es-419") || texto.contains("mx")
            let esCastellano = texto.contains("castellano") || texto.contains("es-es") || texto.contains("spain")
            let esEspanolGeneral = texto.contains("español") || texto.contains("espanol") || texto.contains("spanish")
                || texto.contains("[es]") || texto.contains("(es)") || texto.contains("[esp]") || texto.contains("(esp)")
                || texto.contains("[spa]") || texto.contains("(spa)") || texto.hasPrefix("es ") || texto.hasPrefix("spa")

            if esCastellano { return 3 }
            if esEspanolGeneral && !esLatino { return 2 }
            if esLatino { return 1 }
            return 0
        }

        if let actual = pistas.first(where: { $0.estaSeleccionada }), prioridadEspanol(actual.nombre) >= 2 {
            return true
        }

        if let mejorPista = pistas.max(by: { prioridadEspanol($0.nombre) < prioridadEspanol($1.nombre) }),
           prioridadEspanol(mejorPista.nombre) > 0 {
            if !mejorPista.estaSeleccionada {
                reproductor.currentAudioTrackIndex = mejorPista.indicePista
            }
        }
        return true
    }

    /**
     * Activa la pista de audio elegida en el reproductor VLC.
     *
     * @param pista Opción OpcionPistaReproductor correspondiente a la pista de audio.
     * @param reproductor Instancia VLCMediaPlayer destino.
     */
    func seleccionarAudio(_ pista: OpcionPistaReproductor, en reproductor: VLCMediaPlayer) {
        reproductor.currentAudioTrackIndex = pista.indicePista
    }

    /**
     * Activa la pista de subtítulos elegida o los desactiva por completo si se recibe nil.
     *
     * @param pista Opción OpcionPistaReproductor de subtítulos, o nil para desactivarlos (-1).
     * @param reproductor Instancia VLCMediaPlayer destino.
     */
    func seleccionarSubtitulo(_ pista: OpcionPistaReproductor?, en reproductor: VLCMediaPlayer) {
        reproductor.currentVideoSubTitleIndex = pista?.indicePista ?? -1
    }
}
