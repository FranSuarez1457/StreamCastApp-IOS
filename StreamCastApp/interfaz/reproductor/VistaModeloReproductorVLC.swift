import Foundation
import VLCKitSPM

/// ViewModel coordinador de la reproducción VLCKit que delega reanudación, pistas (con auto-español), cambios de servidor y guardado.
@MainActor
final class VistaModeloReproductorVLC: NSObject, ObservableObject {
    let reproductor = VLCMediaPlayer()

    @Published var estaReproduciendo = false
    @Published var estaCargandoBuffer = true
    @Published var mensajeError: String? = nil
    @Published var segundosActuales: Double = 0
    @Published var segundosTotales: Double = 0
    @Published var pistasAudio: [OpcionPistaReproductor] = []
    @Published var pistasSubtitulos: [OpcionPistaReproductor] = []
    @Published var textoAvisoReanudacion: String? = nil
    @Published var avisoCambioServidor: String? = nil
    @Published var reproduccionFinalizada: Bool = false

    private let controladorReanudacion = ControladorReanudacionReproductor()
    private let controladorPistas = ControladorPistasReproductor()
    private let guardadorProgreso = GuardadorProgresoReproductor()

    private var datosActivos: DatosReproduccion? = nil
    private var urlsCandidatas: [String] = []
    private var indiceUrlActual = 0
    private var renderizadorActual: VLCRendererItem? = nil

    private var temporizadorSincronizacion: Timer? = nil
    private var tareaAvisoReanudacion: Task<Void, Never>? = nil
    private var tareaAvisoCambioServidor: Task<Void, Never>? = nil
    private var reproduccionIniciada = false
    private var audioEspanolAutoseleccionado = false
    private var ultimoTiempoObservadoMs: Int32 = -1
    private var ciclosEstancado = 0

    /**
     * Devuelve la URL de vídeo que se está intentando reproducir actualmente (útil para abrir en reproductor externo).
     *
     * @return Cadena URL activa o la URL principal de los datos recibidos.
     */
    var urlActivaActual: String {
        if indiceUrlActual < urlsCandidatas.count {
            return urlsCandidatas[indiceUrlActual]
        }
        return datosActivos?.urlVideo ?? ""
    }

    /**
     * Inicializa el ViewModel del reproductor VLC asignando el delegado de eventos de VLCMediaPlayer.
     */
    override init() {
        super.init()
        reproductor.delegate = self
    }

    /**
     * Configura la cola de URLs candidatas, la posición de reanudación y el renderizador Google Cast opcional, iniciando la reproducción.
     *
     * @param datos Metadatos y URLs de lanzamiento del contenido.
     * @param renderizador Dispositivo VLCRendererItem opcional si ya hay un Chromecast conectado.
     */
    func iniciar(datos: DatosReproduccion, renderizador: VLCRendererItem? = nil) {
        reproductor.stop()
        datosActivos = datos
        urlsCandidatas = [datos.urlVideo] + datos.urlsAlternativas
        indiceUrlActual = 0
        renderizadorActual = renderizador
        reproduccionIniciada = false
        audioEspanolAutoseleccionado = false
        reproduccionFinalizada = false
        segundosActuales = 0
        segundosTotales = 0
        ultimoTiempoObservadoMs = -1
        ciclosEstancado = 0

        controladorReanudacion.configurar(posicionInicialMs: datos.posicionInicialMs)
        guardadorProgreso.reiniciarTemporizador()

        if controladorReanudacion.saltoPendienteMs > 4_000 {
            segundosActuales = Double(controladorReanudacion.saltoPendienteMs) / 1000.0
            mostrarAvisoReanudacion(paraMs: controladorReanudacion.saltoPendienteMs)
        }

        iniciarTemporizadorSincronizacion()
        cargarUrlActual()
    }

    /**
     * Transfiere la reproducción en curso hacia un dispositivo Google Cast o la devuelve a local conservando el minuto actual.
     *
     * @param renderizador Nuevo VLCRendererItem destino, o nil para reproducir en el dispositivo local.
     */
    func cambiarRenderizador(a renderizador: VLCRendererItem?) {
        let reanudacionMs = Int64(max(0, segundosActuales) * 1000)
        renderizadorActual = renderizador
        reproduccionIniciada = false
        audioEspanolAutoseleccionado = false
        ultimoTiempoObservadoMs = -1
        ciclosEstancado = 0
        controladorReanudacion.configurar(posicionInicialMs: reanudacionMs)

        reproductor.stop()
        reproductor.setRendererItem(renderizador)
        cargarUrlActual()
    }

    /**
     * Carga y reproduce la URL correspondiente al índice actual de urlsCandidatas aplicando caché de red, `:start-time` y Chromecast.
     */
    private func cargarUrlActual() {
        guard indiceUrlActual < urlsCandidatas.count,
              let url = URL(string: urlsCandidatas[indiceUrlActual]) else {
            mensajeError = GestorIdioma.compartido.texto("No se pudo reproducir el vídeo desde ninguna fuente.")
            estaCargandoBuffer = false
            return
        }

        estaCargandoBuffer = true
        mensajeError = nil
        audioEspanolAutoseleccionado = false

        reproductor.setRendererItem(renderizadorActual)
        let medio = VLCMedia(url: url)
        medio.addOption("--network-caching=1500")
        if let segundosInicio = controladorReanudacion.segundosInicioParaMedio() {
            medio.addOption(":start-time=\(segundosInicio)")
        }
        if renderizadorActual != nil {
            medio.addOption("--sout-chromecast-conversion-quality=2")
        }
        reproductor.media = medio
        reproductor.play()
    }

    /**
     * Muestra un aviso visual breve indicando que se ha conmutado automáticamente a un servidor alternativo tras un error.
     *
     * @param numeroServidor Número (1-based) del servidor alternativo activado.
     * @param totalServidores Cantidad total de URLs candidatas disponibles.
     */
    private func mostrarAvisoCambioServidor(numeroServidor: Int, totalServidores: Int) {
        avisoCambioServidor = GestorIdioma.compartido.texto("cambio_servidor_formato", Int64(numeroServidor), Int64(totalServidores))
        tareaAvisoCambioServidor?.cancel()
        tareaAvisoCambioServidor = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            self?.avisoCambioServidor = nil
        }
    }

    /**
     * Muestra un aviso visual breve indicando el minuto exacto desde el cual se está reanudando el vídeo.
     *
     * @param ms Posición de reanudación en milisegundos.
     */
    private func mostrarAvisoReanudacion(paraMs ms: Int64) {
        let totalSegundos = Int(ms / 1000)
        let horas = totalSegundos / 3600
        let minutos = (totalSegundos % 3600) / 60
        let segundos = totalSegundos % 60
        let formateado = horas > 0 ? String(format: "%d:%02d:%02d", horas, minutos, segundos) : String(format: "%02d:%02d", minutos, segundos)
        textoAvisoReanudacion = GestorIdioma.compartido.texto("reanudando_en_formato", formateado)
        tareaAvisoReanudacion?.cancel()
        tareaAvisoReanudacion = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            self?.textoAvisoReanudacion = nil
        }
    }

    /**
     * Inicia un temporizador cada 0,5 segundos para sincronizar progreso, duración, buffering, audio ES y guardado automático.
     */
    private func iniciarTemporizadorSincronizacion() {
        temporizadorSincronizacion?.invalidate()
        temporizadorSincronizacion = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.consultarEstadoReproduccion()
            }
        }
    }

    /**
     * Consulta el estado de VLCMediaPlayer para actualizar reloj, duración HLS, autoselección ES, buffering inteligente, reanudación y auto-guardado.
     */
    private func consultarEstadoReproduccion() {
        let reproduciendoAhora = reproductor.isPlaying
        if estaReproduciendo != reproduciendoAhora { estaReproduciendo = reproduciendoAhora }

        let tiempoActualMs = reproductor.time.intValue
        let duracionMediaMs = reproductor.media?.length.intValue ?? 0
        let restanteMs = abs(reproductor.remainingTime?.intValue ?? 0)
        let mejorDuracionMs: Int32 = duracionMediaMs > 0 ? duracionMediaMs : (tiempoActualMs > 0 && restanteMs > 0 ? tiempoActualMs + restanteMs : 0)

        if mejorDuracionMs > 0 { segundosTotales = Double(mejorDuracionMs) / 1000.0 }
        if tiempoActualMs >= 0 && !controladorReanudacion.estaEsperandoSaltoInicial(tiempoActualMs: tiempoActualMs) {
            segundosActuales = Double(tiempoActualMs) / 1000.0
        }

        if let saltoASegundos = controladorReanudacion.evaluarYAplicarSalto(
            reproductor: reproductor,
            reproduccionIniciada: reproduccionIniciada,
            tiempoActualMs: tiempoActualMs,
            duracionTotalMs: mejorDuracionMs
        ) {
            segundosActuales = saltoASegundos
        }

        if reproduciendoAhora {
            if !audioEspanolAutoseleccionado {
                audioEspanolAutoseleccionado = controladorPistas.intentarAutoseleccionarAudioEspanol(en: reproductor)
            }

            if tiempoActualMs > 0 && tiempoActualMs != ultimoTiempoObservadoMs {
                reproduccionIniciada = true
                ultimoTiempoObservadoMs = tiempoActualMs
                ciclosEstancado = 0
                if estaCargandoBuffer { estaCargandoBuffer = false }
            } else if reproduccionIniciada {
                ciclosEstancado += 1
                if ciclosEstancado >= 4 && !estaCargandoBuffer { estaCargandoBuffer = true }
            } else if renderizadorActual != nil {
                ciclosEstancado += 1
                if ciclosEstancado >= 6 && estaCargandoBuffer { estaCargandoBuffer = false }
            }

            if controladorReanudacion.saltoInicialAplicado,
               let datos = datosActivos,
               segundosTotales > 10,
               segundosActuales > 5,
               guardadorProgreso.debeGuardarAutomaticamente() {
                Task { [weak self] in
                    await self?.guardarProgreso(datos: datos, actualizarInicio: false)
                }
            }
        } else if reproductor.state == .paused || reproductor.state == .stopped || reproductor.state == .ended {
            if estaCargandoBuffer { estaCargandoBuffer = false }
        }
    }

    /**
     * Alterna entre pausa y reproducción activa en VLCMediaPlayer.
     */
    func alternarReproduccion() {
        if reproductor.isPlaying {
            reproductor.pause()
            estaReproduciendo = false
            estaCargandoBuffer = false
        } else {
            reproductor.play()
            estaReproduciendo = true
        }
    }

    /**
     * Desplaza la reproducción de forma relativa sumando o restando segundos respecto a la posición actual.
     *
     * @param segundos Desplazamiento relativo en segundos.
     */
    func saltarRelativo(segundos: Double) {
        let duracionMaxima = segundosTotales > 0 ? segundosTotales : max(segundosActuales + segundos, 0)
        saltarA(segundos: max(0, min(duracionMaxima, segundosActuales + segundos)))
    }

    /**
     * Posiciona el reproductor VLC en un segundo exacto dentro de la línea de tiempo del vídeo.
     *
     * @param segundos Segundo objetivo al que se desea saltar.
     */
    func saltarA(segundos: Double) {
        controladorReanudacion.marcarSaltoManualUsuario()
        let milisegundos = Int32(max(0, segundos) * 1000.0)
        if segundosTotales > 0 {
            reproductor.position = min(0.995, max(0.0, Float(segundos / segundosTotales)))
        } else {
            reproductor.time = VLCTime(int: milisegundos)
        }
        segundosActuales = max(0, segundos)
        ultimoTiempoObservadoMs = milisegundos
    }

    /**
     * Carga las pistas disponibles de audio y subtítulos delegando en ControladorPistasReproductor.
     */
    func cargarOpcionesPistas() {
        let cargadas = controladorPistas.cargarPistas(desde: reproductor)
        pistasAudio = cargadas.audio
        pistasSubtitulos = cargadas.subtitulos
    }

    /**
     * Activa la pista de audio elegida por el usuario.
     *
     * @param pista Opción OpcionPistaReproductor seleccionada.
     */
    func seleccionarAudio(_ pista: OpcionPistaReproductor) {
        audioEspanolAutoseleccionado = true
        controladorPistas.seleccionarAudio(pista, en: reproductor)
    }

    /**
     * Activa o desactiva la pista de subtítulos elegida por el usuario.
     *
     * @param pista Opción OpcionPistaReproductor seleccionada, o nil para desactivar subtítulos.
     */
    func seleccionarSubtitulo(_ pista: OpcionPistaReproductor?) {
        controladorPistas.seleccionarSubtitulo(pista, en: reproductor)
    }

    /**
     * Persiste el progreso actual delegando en GuardadorProgresoReproductor.
     *
     * @param datos Metadatos del contenido reproducido.
     * @param actualizarInicio Indica si debe actualizar la fila "Continuar viendo" de Inicio.
     */
    func guardarProgreso(datos: DatosReproduccion, actualizarInicio: Bool = true) async {
        await guardadorProgreso.guardar(
            datos: datos,
            segundosActuales: segundosActuales,
            segundosTotales: segundosTotales,
            controladorReanudacion: controladorReanudacion,
            actualizarInicio: actualizarInicio
        )
    }

    /**
     * Detiene el temporizador y VLCKit, libera el renderizador Cast y desvincula el delegado al cerrar el reproductor.
     */
    func liberarRecursos() {
        temporizadorSincronizacion?.invalidate()
        temporizadorSincronizacion = nil
        tareaAvisoReanudacion?.cancel()
        tareaAvisoReanudacion = nil
        tareaAvisoCambioServidor?.cancel()
        tareaAvisoCambioServidor = nil
        reproductor.stop()
        reproductor.setRendererItem(nil)
        reproductor.delegate = nil
    }
}

extension VistaModeloReproductorVLC: VLCMediaPlayerDelegate {
    /**
     * Delegado Objective-C de VLCKit invocado cuando cambia el estado del reproductor (playing, paused, opening, error, ended).
     *
     * @param aNotification Notificación VLCMediaPlayerStateChanged emitida por libvlc.
     */
    @objc nonisolated func mediaPlayerStateChanged(_ aNotification: Notification) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            switch self.reproductor.state {
            case .playing:
                self.estaReproduciendo = true
                self.reproduccionIniciada = true
                self.estaCargandoBuffer = false
                self.ciclosEstancado = 0
                if !self.audioEspanolAutoseleccionado {
                    self.audioEspanolAutoseleccionado = self.controladorPistas.intentarAutoseleccionarAudioEspanol(en: self.reproductor)
                }
                if let duracionMs = self.reproductor.media?.length.intValue, duracionMs > 0 {
                    self.segundosTotales = Double(duracionMs) / 1000.0
                    if let salto = self.controladorReanudacion.evaluarYAplicarSalto(
                        reproductor: self.reproductor,
                        reproduccionIniciada: true,
                        tiempoActualMs: self.reproductor.time.intValue,
                        duracionTotalMs: duracionMs
                    ) {
                        self.segundosActuales = salto
                    }
                }
            case .paused:
                self.estaReproduciendo = false
                self.estaCargandoBuffer = false
            case .opening:
                self.estaCargandoBuffer = true
            case .buffering:
                if !self.reproduccionIniciada { self.estaCargandoBuffer = true }
            case .error:
                self.indiceUrlActual += 1
                if self.indiceUrlActual < self.urlsCandidatas.count {
                    self.mostrarAvisoCambioServidor(
                        numeroServidor: self.indiceUrlActual + 1,
                        totalServidores: self.urlsCandidatas.count
                    )
                    self.cargarUrlActual()
                } else {
                    self.estaCargandoBuffer = false
                    self.estaReproduciendo = false
                    self.mensajeError = GestorIdioma.compartido.texto("Error al reproducir el stream en VLC.")
                }
            case .ended:
                self.estaReproduciendo = false
                self.estaCargandoBuffer = false
                self.reproduccionFinalizada = true
            case .stopped:
                self.estaReproduciendo = false
                self.estaCargandoBuffer = false
            @unknown default:
                break
            }
        }
    }

    /**
     * Delegado Objective-C de VLCKit invocado al avanzar el reloj de reproducción para actualizar tiempo y duración.
     *
     * @param aNotification Notificación VLCMediaPlayerTimeChanged emitida por libvlc.
     */
    @objc nonisolated func mediaPlayerTimeChanged(_ aNotification: Notification) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let tiempoActualMs = self.reproductor.time.intValue
            let duracionMs = self.reproductor.media?.length.intValue ?? 0
            let restanteMs = abs(self.reproductor.remainingTime?.intValue ?? 0)

            if tiempoActualMs >= 0 {
                if !self.controladorReanudacion.estaEsperandoSaltoInicial(tiempoActualMs: tiempoActualMs) {
                    self.segundosActuales = Double(tiempoActualMs) / 1000.0
                }
                if tiempoActualMs > 0 {
                    self.reproduccionIniciada = true
                    self.estaReproduciendo = self.reproductor.isPlaying
                    self.estaCargandoBuffer = false
                    self.ultimoTiempoObservadoMs = tiempoActualMs
                    self.ciclosEstancado = 0
                }
            }

            let duracionEfectivaMs: Int32 = duracionMs > 0 ? duracionMs : (tiempoActualMs > 0 && restanteMs > 0 ? tiempoActualMs + restanteMs : 0)
            if duracionEfectivaMs > 0 { self.segundosTotales = Double(duracionEfectivaMs) / 1000.0 }

            if let salto = self.controladorReanudacion.evaluarYAplicarSalto(
                reproductor: self.reproductor,
                reproduccionIniciada: self.reproduccionIniciada,
                tiempoActualMs: tiempoActualMs,
                duracionTotalMs: duracionEfectivaMs
            ) {
                self.segundosActuales = salto
            }
        }
    }
}
