import Foundation
import VLCKitSPM

/// Controlador especializado en el salto inicial verificado de reanudación (Continuar viendo / cambio a Chromecast).
@MainActor
final class ControladorReanudacionReproductor {
    private(set) var saltoInicialSolicitadoMs: Int64 = 0
    private(set) var saltoPendienteMs: Int64 = 0
    private(set) var saltoInicialAplicado: Bool = true
    private(set) var saltoInicialConfirmado: Bool = true

    private var reintentosSalto: Int = 0
    private var fechaUltimoIntentoSalto: Date? = nil

    /**
     * Configura una nueva posición objetivo de reanudación (o la desactiva si es menor o igual a 4 segundos).
     *
     * @param posicionInicialMs Posición deseada en milisegundos.
     */
    func configurar(posicionInicialMs: Int64) {
        saltoInicialSolicitadoMs = posicionInicialMs > 4_000 ? posicionInicialMs : 0
        saltoPendienteMs = saltoInicialSolicitadoMs
        saltoInicialAplicado = (saltoPendienteMs == 0)
        saltoInicialConfirmado = (saltoPendienteMs == 0)
        reintentosSalto = 0
        fechaUltimoIntentoSalto = nil
    }

    /**
     * Devuelve el parámetro de arranque en segundos para `:start-time` de libVLC si corresponde reanudar.
     *
     * @return Número entero de segundos de inicio, o nil si el vídeo debe empezar desde 00:00.
     */
    func segundosInicioParaMedio() -> Int? {
        guard saltoPendienteMs > 4_000 else { return nil }
        return Int(saltoPendienteMs / 1000)
    }

    /**
     * Indica si el reloj de la interfaz debe ignorar momentáneamente lecturas cercanas a 0 mientras finaliza el salto inicial.
     *
     * @param tiempoActualMs Posición actual reportada por VLCMediaPlayer en milisegundos.
     * @return true si aún estamos esperando a que se aplique el salto inicial; false en caso contrario.
     */
    func estaEsperandoSaltoInicial(tiempoActualMs: Int32) -> Bool {
        !saltoInicialAplicado && saltoPendienteMs > 4_000 && Int64(tiempoActualMs) < saltoPendienteMs - 15_000
    }

    /**
     * Determina si el progreso actual debe bloquearse para no sobrescribir un minuto guardado previamente tras un seek sin confirmar.
     *
     * @param posicionActualMs Posición actual en milisegundos que se pretende guardar.
     * @return true si se debe abortar el guardado por seguridad; false si es seguro guardar.
     */
    func debeBloquearSobrescritura(posicionActualMs: Int64) -> Bool {
        saltoInicialSolicitadoMs > 15_000 && !saltoInicialConfirmado && posicionActualMs < saltoInicialSolicitadoMs - 15_000
    }

    /**
     * Confirma inmediatamente la posición cuando el usuario mueve manualmente la barra o usa doble toque.
     */
    func marcarSaltoManualUsuario() {
        saltoInicialAplicado = true
        saltoInicialConfirmado = true
        saltoPendienteMs = 0
    }

    /**
     * Evalúa el estado de VLCMediaPlayer y reintenta aplicar el salto inicial hasta confirmar que VLC llegó a la posición objetivo.
     *
     * @param reproductor Instancia VLCMediaPlayer activa.
     * @param reproduccionIniciada Indica si el vídeo ya empezó a avanzar fotogramas.
     * @param tiempoActualMs Tiempo actual reportado por VLC en milisegundos.
     * @param duracionTotalMs Duración total conocida en milisegundos.
     * @return Posición objetivo en segundos si se ejecutó un salto en esta iteración, o nil si no hubo cambios.
     */
    func evaluarYAplicarSalto(
        reproductor: VLCMediaPlayer,
        reproduccionIniciada: Bool,
        tiempoActualMs: Int32,
        duracionTotalMs: Int32
    ) -> Double? {
        guard !saltoInicialAplicado, saltoPendienteMs > 4_000, reproductor.isPlaying else { return nil }

        let objetivoSeguroMs: Int64 = duracionTotalMs > 15_000
            ? min(saltoPendienteMs, Int64(duracionTotalMs) - 10_000)
            : saltoPendienteMs

        if tiempoActualMs > 0 && Int64(tiempoActualMs) >= objetivoSeguroMs - 15_000 {
            saltoInicialAplicado = true
            saltoInicialConfirmado = true
            saltoPendienteMs = 0
            return nil
        }

        let listoParaSaltar = reproduccionIniciada && tiempoActualMs > 500 && (reproductor.isSeekable || duracionTotalMs > 10_000)
        guard listoParaSaltar else { return nil }

        if let ultimoIntento = fechaUltimoIntentoSalto, Date().timeIntervalSince(ultimoIntento) < 1.2 {
            return nil
        }

        if reintentosSalto >= 10 {
            saltoInicialAplicado = true
            saltoPendienteMs = 0
            return nil
        }

        reintentosSalto += 1
        fechaUltimoIntentoSalto = Date()

        let valorInt32 = Int32(min(objetivoSeguroMs, Int64(Int32.max)))
        reproductor.time = VLCTime(int: valorInt32)
        if duracionTotalMs > 0 {
            let proporcion = Float(objetivoSeguroMs) / Float(duracionTotalMs)
            reproductor.position = min(0.99, max(0.0, proporcion))
        }
        return Double(objetivoSeguroMs) / 1000.0
    }
}
