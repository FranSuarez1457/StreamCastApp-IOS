import SwiftUI
import UIKit
import VLCKitSPM

struct PlayerView: View {
    let payload: PlayerLaunchPayload

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var controller = VLCPlayerViewModel()
    @ObservedObject private var castManager = CastManager.shared

    @State private var showTracksSheet = false
    @State private var showCastSheet = false
    @State private var showControls = true
    @State private var isDraggingSlider = false
    @State private var sliderPosition: Double = 0
    @State private var autoHideTask: Task<Void, Never>? = nil

    // Feedback visual para doble toque izquierda / derecha
    @State private var seekOverlayDirection: SeekDirection? = nil
    @State private var seekOverlayTask: Task<Void, Never>? = nil

    private enum SeekDirection {
        case backward
        case forward
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            // Superficie de vídeo VLCKit
            VLCVideoSurfaceView(player: controller.mediaPlayer)
                .ignoresSafeArea()

            // Pantalla informativa cuando se está enviando a Google Cast / Chromecast
            if let castDevice = castManager.activeCastDevice {
                VStack(spacing: 14) {
                    Image(systemName: "tv.badge.wifi.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(Color.castOrange)
                    Text("Enviando a \(castDevice.name)")
                        .font(.title3.bold())
                        .foregroundStyle(.white)
                    Text(payload.title)
                        .font(.subheadline)
                        .foregroundStyle(Color.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                }
                .allowsHitTesting(false)
            }

            // Capa de gestos táctiles: toque simple (mostrar/ocultar) y doble toque izq/der (±10 s)
            HStack(spacing: 0) {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) {
                        triggerDoubleTapSeek(.backward)
                    }
                    .onTapGesture(count: 1) {
                        toggleControlsVisibility()
                    }

                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) {
                        triggerDoubleTapSeek(.forward)
                    }
                    .onTapGesture(count: 1) {
                        toggleControlsVisibility()
                    }
            }
            .ignoresSafeArea()

            // Feedback breve del doble toque (-10 s / +10 s)
            if let direction = seekOverlayDirection {
                HStack {
                    if direction == .backward {
                        seekFeedbackPill(icon: "backward.fill", text: "-10 s")
                            .padding(.leading, 48)
                        Spacer()
                    } else {
                        Spacer()
                        seekFeedbackPill(icon: "forward.fill", text: "+10 s")
                            .padding(.trailing, 48)
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.92)))
                .allowsHitTesting(false)
            }

            // Feedback breve de reanudación desde el minuto guardado
            if let resumeText = controller.resumeBannerText {
                VStack {
                    HStack(spacing: 8) {
                        Image(systemName: "clock.arrow.circlepath")
                            .foregroundStyle(Color.primaryAccentBright)
                        Text(resumeText)
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(Color.black.opacity(0.78))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.primaryAccentBright.opacity(0.55), lineWidth: 1))
                    .padding(.top, 64)
                    Spacer()
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
                .allowsHitTesting(false)
            }

            // Indicador de carga: solo visible antes del primer fotograma o en pausa real de red
            if controller.isBuffering && controller.errorMessage == nil {
                ProgressView()
                    .scaleEffect(1.4)
                    .tint(.primaryAccentBright)
                    .allowsHitTesting(false)
            }

            // Error de reproducción
            if let errorMsg = controller.errorMessage {
                VStack(spacing: 14) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.largeTitle)
                        .foregroundStyle(Color.secondaryAccent)
                    Text(errorMsg)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)
                    Button("Cerrar reproductor") {
                        dismiss()
                    }
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Color.primaryAccent)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                }
                .padding()
                .background(Color.black.opacity(0.85))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }

            // Interfaz de controles minimalista con auto-ocultado
            if showControls && controller.errorMessage == nil {
                VStack {
                    // Barra superior
                    HStack(spacing: 12) {
                        Button {
                            Task {
                                await controller.saveProgress(payload: payload)
                                dismiss()
                            }
                        } label: {
                            Image(systemName: "chevron.left.circle.fill")
                                .font(.title2)
                                .foregroundStyle(.white, Color.black.opacity(0.6))
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(payload.title)
                                .font(.subheadline.bold())
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if let castName = castManager.activeDisplayName {
                                Text("Enviando a \(castName)")
                                    .font(.caption2.bold())
                                    .foregroundStyle(Color.castOrange)
                            }
                        }

                        Spacer()

                        Button {
                            cancelAutoHide()
                            controller.loadTrackOptions()
                            showTracksSheet = true
                        } label: {
                            Image(systemName: "captions.bubble.fill")
                                .font(.title3)
                                .foregroundStyle(.white)
                                .padding(8)
                                .background(Color.black.opacity(0.55))
                                .clipShape(Circle())
                        }

                        Button {
                            cancelAutoHide()
                            castManager.startDiscovery()
                            showCastSheet = true
                        } label: {
                            Image(systemName: castManager.isAnyCastActive ? "tv.badge.wifi.fill" : "tv.badge.wifi")
                                .font(.title3)
                                .foregroundStyle(castManager.isAnyCastActive ? Color.castOrange : .white)
                                .padding(8)
                                .background(Color.black.opacity(0.55))
                                .clipShape(Circle())
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 14)

                    Spacer()

                    // Único botón central: Play / Pause (adelantar/retroceder con doble toque)
                    Button {
                        controller.togglePlayPause()
                        if controller.isPlaying {
                            scheduleAutoHide()
                        } else {
                            cancelAutoHide()
                        }
                    } label: {
                        Image(systemName: controller.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 64))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.6), radius: 10, y: 4)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    // Barra inferior de progreso con duración real sincronizada
                    VStack(spacing: 6) {
                        Slider(
                            value: Binding(
                                get: { isDraggingSlider ? sliderPosition : controller.currentSeconds },
                                set: { sliderPosition = $0 }
                            ),
                            in: 0...max(controller.totalSeconds, 1),
                            onEditingChanged: { editing in
                                isDraggingSlider = editing
                                if editing {
                                    cancelAutoHide()
                                } else {
                                    controller.seekTo(seconds: sliderPosition)
                                    scheduleAutoHide()
                                }
                            }
                        )
                        .tint(.primaryAccentBright)

                        HStack {
                            Text(formatTime(isDraggingSlider ? sliderPosition : controller.currentSeconds))
                            Spacer()
                            Text(formatTime(controller.totalSeconds))
                        }
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(Color.white.opacity(0.85))
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 18)
                }
                .background(
                    LinearGradient(
                        colors: [Color.black.opacity(0.65), .clear, Color.black.opacity(0.75)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                )
                .transition(.opacity)
            }
        }
        .statusBarHidden(!showControls)
        .persistentSystemOverlays(.hidden)
        .sheet(isPresented: $showTracksSheet, onDismiss: { scheduleAutoHide() }) {
            AudioSubtitlesSheet(
                audioTracks: controller.audioTracks,
                subtitleTracks: controller.subtitleTracks,
                onSelectAudio: { controller.selectAudio($0) },
                onSelectSubtitle: { controller.selectSubtitle($0) }
            )
        }
        .sheet(isPresented: $showCastSheet, onDismiss: { scheduleAutoHide() }) {
            CastDevicesSheet()
        }
        .onChange(of: controller.isPlaying) { playing in
            if playing {
                scheduleAutoHide()
            } else {
                cancelAutoHide()
                withAnimation(.easeInOut(duration: 0.2)) {
                    showControls = true
                }
            }
        }
        .onChange(of: castManager.activeCastDevice) { newDevice in
            controller.switchRenderer(to: newDevice?.rendererItem)
        }
        .onChange(of: scenePhase) { phase in
            if phase == .background || phase == .inactive {
                Task { await controller.saveProgress(payload: payload) }
            }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            castManager.startDiscovery()
            controller.start(payload: payload, renderer: castManager.activeCastDevice?.rendererItem)
            scheduleAutoHide()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            cancelAutoHide()
            seekOverlayTask?.cancel()
            Task { await controller.saveProgress(payload: payload) }
            controller.cleanup()
        }
    }

    /**
     * Construye la cápsula visual temporal que confirma el salto de ±10 s al hacer doble toque.
     *
     * @param icon Nombre del símbolo SF Symbol ("backward.fill" o "forward.fill").
     * @param text Texto descriptivo del salto ("-10 s" o "+10 s").
     * @return Vista estilizada en formato cápsula translúcida.
     */
    private func seekFeedbackPill(icon: String, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
            Text(text)
        }
        .font(.headline.bold())
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(Color.black.opacity(0.72))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.primaryAccentBright.opacity(0.6), lineWidth: 1))
    }

    /**
     * Alterna la visibilidad de la superposición de controles y reprograma el auto-ocultado si está reproduciendo.
     */
    private func toggleControlsVisibility() {
        withAnimation(.easeInOut(duration: 0.25)) {
            showControls.toggle()
        }
        if showControls && controller.isPlaying {
            scheduleAutoHide()
        } else {
            cancelAutoHide()
        }
    }

    /**
     * Ejecuta un salto de 10 segundos hacia atrás o hacia delante tras un doble toque y muestra feedback visual breve.
     *
     * @param direction Dirección del salto (.backward o .forward).
     */
    private func triggerDoubleTapSeek(_ direction: SeekDirection) {
        let delta: Double = direction == .forward ? 10 : -10
        controller.seekBy(seconds: delta)

        withAnimation(.easeOut(duration: 0.15)) {
            seekOverlayDirection = direction
        }
        seekOverlayTask?.cancel()
        seekOverlayTask = Task {
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                seekOverlayDirection = nil
            }
        }

        if showControls && controller.isPlaying {
            scheduleAutoHide()
        }
    }

    /**
     * Programa una tarea asíncrona que oculta automáticamente los controles tras 3,5 segundos de inactividad durante la reproducción.
     */
    private func scheduleAutoHide() {
        cancelAutoHide()
        guard controller.isPlaying, !isDraggingSlider, !showTracksSheet, !showCastSheet else { return }
        autoHideTask = Task {
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard !Task.isCancelled else { return }
            if controller.isPlaying && !isDraggingSlider && !showTracksSheet && !showCastSheet {
                withAnimation(.easeInOut(duration: 0.28)) {
                    showControls = false
                }
            }
        }
    }

    /**
     * Cancela cualquier temporizador pendiente de auto-ocultado de la interfaz del reproductor.
     */
    private func cancelAutoHide() {
        autoHideTask?.cancel()
        autoHideTask = nil
    }

    /**
     * Formatea una duración en segundos al formato reloj "MM:SS" o "H:MM:SS".
     *
     * @param seconds Cantidad de segundos a formatear.
     * @return Cadena legible de tiempo (por ejemplo, "1:24:09" o "04:15").
     */
    private func formatTime(_ seconds: Double) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "00:00" }
        let total = Int(seconds)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
    }
}

private struct VLCVideoSurfaceView: UIViewRepresentable {
    let player: VLCMediaPlayer

    /**
     * Crea la vista UIView negra nativa de UIKit y la asigna como superficie drawable de VLCMediaPlayer.
     *
     * @param context Contexto de representación UIViewRepresentable de SwiftUI.
     * @return UIView donde VLC renderiza los fotogramas del vídeo.
     */
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .black
        player.drawable = view
        return view
    }

    /**
     * Garantiza que VLCMediaPlayer mantenga vinculada la vista UIView activa ante actualizaciones de SwiftUI.
     *
     * @param uiView Superficie UIView existente.
     * @param context Contexto de representación UIViewRepresentable.
     */
    func updateUIView(_ uiView: UIView, context: Context) {
        if (player.drawable as? UIView) !== uiView {
            player.drawable = uiView
        }
    }
}

@MainActor
final class VLCPlayerViewModel: NSObject, ObservableObject {
    let mediaPlayer = VLCMediaPlayer()

    @Published var isPlaying = false
    @Published var isBuffering = true
    @Published var errorMessage: String? = nil
    @Published var currentSeconds: Double = 0
    @Published var totalSeconds: Double = 0
    @Published var audioTracks: [PlayerTrackOption] = []
    @Published var subtitleTracks: [PlayerTrackOption] = []
    @Published var resumeBannerText: String? = nil

    private var activePayload: PlayerLaunchPayload? = nil
    private var candidateUrls: [String] = []
    private var currentUrlIndex = 0
    private var pendingSeekMs: Int64 = 0
    private var hasAppliedInitialSeek = true
    private var seekRetryCount = 0
    private var lastSeekAttemptDate: Date? = nil
    private var lastAutoSaveDate: Date = .distantPast
    private var currentRenderer: VLCRendererItem? = nil

    private var syncTimer: Timer? = nil
    private var resumeBannerTask: Task<Void, Never>? = nil
    private var hasStartedPlayback = false
    private var lastObservedTimeMs: Int32 = -1
    private var stallTicks = 0

    /**
     * Inicializa el ViewModel del reproductor VLC asignando el delegado de eventos de VLCMediaPlayer.
     */
    override init() {
        super.init()
        mediaPlayer.delegate = self
    }

    /**
     * Configura la cola de URLs candidatas, posición inicial y renderer Google Cast opcional, iniciando la reproducción.
     *
     * @param payload Metadatos y URLs de lanzamiento del contenido.
     * @param renderer Dispositivo VLCRendererItem opcional si ya hay un Chromecast conectado.
     */
    func start(payload: PlayerLaunchPayload, renderer: VLCRendererItem? = nil) {
        activePayload = payload
        candidateUrls = [payload.videoUrl] + payload.alternativeUrls
        currentUrlIndex = 0
        pendingSeekMs = payload.startPositionMs > 4_000 ? payload.startPositionMs : 0
        hasAppliedInitialSeek = (pendingSeekMs == 0)
        seekRetryCount = 0
        lastSeekAttemptDate = nil
        lastAutoSaveDate = Date()
        currentRenderer = renderer
        hasStartedPlayback = false
        lastObservedTimeMs = -1
        stallTicks = 0

        if pendingSeekMs > 4_000 {
            currentSeconds = Double(pendingSeekMs) / 1000.0
            showResumeBanner(forMs: pendingSeekMs)
        }

        startSyncTimer()
        loadCurrentUrl()
    }

    /**
     * Transfiere la reproducción en curso hacia un dispositivo Google Cast o la devuelve a la pantalla local conservando el minuto actual.
     *
     * @param renderer Nuevo VLCRendererItem destino, o nil para reproducir localmente en el iPhone/iPad.
     */
    func switchRenderer(to renderer: VLCRendererItem?) {
        let resumeMs = Int64(max(0, currentSeconds) * 1000)
        currentRenderer = renderer
        pendingSeekMs = resumeMs > 4_000 ? resumeMs : 0
        hasAppliedInitialSeek = (pendingSeekMs == 0)
        seekRetryCount = 0
        lastSeekAttemptDate = nil
        hasStartedPlayback = false
        lastObservedTimeMs = -1
        stallTicks = 0

        mediaPlayer.stop()
        mediaPlayer.setRendererItem(renderer)
        loadCurrentUrl()
    }

    /**
     * Carga y reproduce la URL correspondiente al índice actual de candidateUrls con opciones de caché de red, `:start-time` y Chromecast.
     */
    private func loadCurrentUrl() {
        guard currentUrlIndex < candidateUrls.count,
              let url = URL(string: candidateUrls[currentUrlIndex]) else {
            errorMessage = "No se pudo reproducir el vídeo desde ninguna fuente."
            isBuffering = false
            return
        }

        isBuffering = true
        errorMessage = nil

        mediaPlayer.setRendererItem(currentRenderer)
        let media = VLCMedia(url: url)
        media.addOption("--network-caching=1500")
        if pendingSeekMs > 4_000 {
            let startSec = Int(pendingSeekMs / 1000)
            media.addOption(":start-time=\(startSec)")
        }
        if currentRenderer != nil {
            media.addOption("--sout-chromecast-conversion-quality=2")
        }
        mediaPlayer.media = media
        mediaPlayer.play()
    }

    /**
     * Muestra un aviso visual temporal indicando el minuto exacto desde el que se está reanudando la reproducción.
     *
     * @param ms Posición objetivo de reanudación en milisegundos.
     */
    private func showResumeBanner(forMs ms: Int64) {
        let totalSec = Int(ms / 1000)
        let h = totalSec / 3600
        let m = (totalSec % 3600) / 60
        let s = totalSec % 60
        let formatted = h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%02d:%02d", m, s)
        resumeBannerText = "Reanudando en \(formatted)"
        resumeBannerTask?.cancel()
        resumeBannerTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            self?.resumeBannerText = nil
        }
    }

    /**
     * Inicia un temporizador cada 0,5 segundos para sincronizar tiempo, duración real y estado de buffering con VLCKit.
     */
    private func startSyncTimer() {
        syncTimer?.invalidate()
        syncTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.pollPlaybackState()
            }
        }
    }

    /**
     * Consulta el estado real de VLCMediaPlayer para actualizar progreso, duración (con respaldo HLS), verificar reanudación y guardar progreso periódico.
     */
    private func pollPlaybackState() {
        let playingNow = mediaPlayer.isPlaying
        if isPlaying != playingNow {
            isPlaying = playingNow
        }

        let curMs = mediaPlayer.time.intValue
        let lengthMs = mediaPlayer.media?.length.intValue ?? 0
        let remainingMs = abs(mediaPlayer.remainingTime?.intValue ?? 0)

        let bestDurationMs: Int32
        if lengthMs > 0 {
            bestDurationMs = lengthMs
        } else if curMs > 0 && remainingMs > 0 {
            bestDurationMs = curMs + remainingMs
        } else {
            bestDurationMs = 0
        }

        if bestDurationMs > 0 {
            totalSeconds = Double(bestDurationMs) / 1000.0
        }

        // Solo sobrescribir currentSeconds con 0..N segundos si no estamos esperando a que se aplique el salto inicial
        if curMs >= 0 {
            let waitingForInitialJump = !hasAppliedInitialSeek && pendingSeekMs > 4_000 && Int64(curMs) < pendingSeekMs - 15_000
            if !waitingForInitialJump {
                currentSeconds = Double(curMs) / 1000.0
            }
        }

        applyPendingSeekIfNeeded(currentTimeMs: curMs, totalDurationMs: bestDurationMs)

        // Gestión inteligente de buffering: nunca se queda atascado si el vídeo avanza
        if playingNow {
            if curMs > 0 && curMs != lastObservedTimeMs {
                hasStartedPlayback = true
                lastObservedTimeMs = curMs
                stallTicks = 0
                if isBuffering {
                    isBuffering = false
                }
            } else if hasStartedPlayback {
                stallTicks += 1
                if stallTicks >= 4 && !isBuffering {
                    isBuffering = true
                }
            } else if currentRenderer != nil {
                // En Chromecast el tiempo puede tardar unos segundos en reportarse tras arrancar
                stallTicks += 1
                if stallTicks >= 6 && isBuffering {
                    isBuffering = false
                }
            }

            // Guardado periódico automático cada 15 segundos durante reproducción activa
            if hasAppliedInitialSeek,
               let payload = activePayload,
               totalSeconds > 10,
               currentSeconds > 5,
               Date().timeIntervalSince(lastAutoSaveDate) >= 15 {
                lastAutoSaveDate = Date()
                Task { [weak self] in
                    await self?.saveProgress(payload: payload, refreshHome: false)
                }
            }
        } else if mediaPlayer.state == .paused || mediaPlayer.state == .stopped || mediaPlayer.state == .ended {
            if isBuffering {
                isBuffering = false
            }
        }
    }

    /**
     * Aplica y verifica el salto inicial pendiente (reanudación de "Continuar viendo" o cambio de Chromecast),
     * reintentando hasta que VLCKit confirme realmente el avance a la posición objetivo.
     *
     * @param currentTimeMs Tiempo actual reportado por VLCMediaPlayer en milisegundos.
     * @param totalDurationMs Duración total conocida del vídeo en milisegundos.
     */
    private func applyPendingSeekIfNeeded(currentTimeMs: Int32, totalDurationMs: Int32) {
        guard !hasAppliedInitialSeek, pendingSeekMs > 4_000, mediaPlayer.isPlaying else { return }

        let safeTargetMs: Int64
        if totalDurationMs > 15_000 {
            safeTargetMs = min(pendingSeekMs, Int64(totalDurationMs) - 10_000)
        } else {
            safeTargetMs = pendingSeekMs
        }

        // Si ya aterrizó cerca de la posición objetivo (vía `:start-time` o un salto previo), damos la reanudación por completada
        if currentTimeMs > 0 && Int64(currentTimeMs) >= safeTargetMs - 15_000 {
            hasAppliedInitialSeek = true
            pendingSeekMs = 0
            return
        }

        // Esperar a que el stream empiece a decodificar o reporte duración y capacidad de seek
        let readyToSeek = (hasStartedPlayback || currentTimeMs > 0 || totalDurationMs > 10_000) && (mediaPlayer.isSeekable || totalDurationMs > 0)
        guard readyToSeek else { return }

        // Espaciar reintentos 1,2 s para dar tiempo al demuxer/buffer de red a posicionarse
        if let lastAttempt = lastSeekAttemptDate, Date().timeIntervalSince(lastAttempt) < 1.2 {
            return
        }

        if seekRetryCount >= 6 {
            hasAppliedInitialSeek = true
            pendingSeekMs = 0
            return
        }

        seekRetryCount += 1
        lastSeekAttemptDate = Date()

        let clampedInt32 = Int32(min(safeTargetMs, Int64(Int32.max)))
        mediaPlayer.time = VLCTime(int: clampedInt32)
        if totalDurationMs > 0 {
            let ratio = Float(safeTargetMs) / Float(totalDurationMs)
            mediaPlayer.position = min(0.99, max(0.0, ratio))
        }
        currentSeconds = Double(safeTargetMs) / 1000.0
    }

    /**
     * Alterna entre pausa y reproducción activa en VLCMediaPlayer actualizando inmediatamente el estado visual.
     */
    func togglePlayPause() {
        if mediaPlayer.isPlaying {
            mediaPlayer.pause()
            isPlaying = false
            isBuffering = false
        } else {
            mediaPlayer.play()
            isPlaying = true
        }
    }

    /**
     * Desplaza la reproducción de forma relativa sumando o restando segundos respecto a la posición actual.
     *
     * @param seconds Desplazamiento relativo en segundos (negativo para retroceder, positivo para adelantar).
     */
    func seekBy(seconds: Double) {
        let maxDur = totalSeconds > 0 ? totalSeconds : max(currentSeconds + seconds, 0)
        let target = max(0, min(maxDur, currentSeconds + seconds))
        seekTo(seconds: target)
    }

    /**
     * Posiciona el reproductor VLC en un segundo exacto dentro de la línea de tiempo del vídeo.
     *
     * @param seconds Segundo objetivo al que se desea saltar.
     */
    func seekTo(seconds: Double) {
        // Si el usuario mueve manualmente la barra o hace doble toque, cancelamos el salto inicial automático
        hasAppliedInitialSeek = true
        pendingSeekMs = 0
        let clampedMs = Int32(max(0, seconds) * 1000.0)
        if totalSeconds > 0 {
            let position = Float(seconds / totalSeconds)
            mediaPlayer.position = min(0.995, max(0.0, position))
        } else {
            mediaPlayer.time = VLCTime(int: clampedMs)
        }
        currentSeconds = max(0, seconds)
        lastObservedTimeMs = clampedMs
    }

    /**
     * Lee las pistas de audio y subtítulos disponibles actualmente en VLCMediaPlayer para mostrarlas en la hoja de selección.
     */
    func loadTrackOptions() {
        let currentAudio = mediaPlayer.currentAudioTrackIndex
        let audioIndexes = mediaPlayer.audioTrackIndexes as? [NSNumber] ?? []
        let audioNames = mediaPlayer.audioTrackNames as? [String] ?? []
        audioTracks = zip(audioIndexes, audioNames).compactMap { idxNum, name in
            let idx = idxNum.int32Value
            guard idx >= 0 else { return nil }
            return PlayerTrackOption(id: "a_\(idx)", trackIndex: idx, name: name, isSelected: idx == currentAudio)
        }

        let currentSub = mediaPlayer.currentVideoSubTitleIndex
        let subIndexes = mediaPlayer.videoSubTitlesIndexes as? [NSNumber] ?? []
        let subNames = mediaPlayer.videoSubTitlesNames as? [String] ?? []
        subtitleTracks = zip(subIndexes, subNames).compactMap { idxNum, name in
            let idx = idxNum.int32Value
            guard idx >= 0 else { return nil }
            return PlayerTrackOption(id: "s_\(idx)", trackIndex: idx, name: name, isSelected: idx == currentSub)
        }
    }

    /**
     * Activa la pista de audio elegida por el usuario en el reproductor VLC.
     *
     * @param track Opción PlayerTrackOption correspondiente a la pista de audio deseada.
     */
    func selectAudio(_ track: PlayerTrackOption) {
        mediaPlayer.currentAudioTrackIndex = track.trackIndex
    }

    /**
     * Selecciona una pista de subtítulos en VLC o los desactiva por completo si se recibe nil.
     *
     * @param track Opción PlayerTrackOption de subtítulos a activar, o nil para desactivarlos (índice -1).
     */
    func selectSubtitle(_ track: PlayerTrackOption?) {
        mediaPlayer.currentVideoSubTitleIndex = track?.trackIndex ?? -1
    }

    /**
     * Persiste el progreso actual en local y Supabase, y marca automáticamente el título como visto si alcanza o supera el 90%.
     *
     * @param payload Metadatos del contenido en reproducción necesarios para guardar el historial.
     * @param refreshHome Si es true refresca la fila "Continuar viendo" de Inicio al finalizar el guardado.
     */
    func saveProgress(payload: PlayerLaunchPayload, refreshHome: Bool = true) async {
        guard totalSeconds > 0 else { return }
        // Evitar sobrescribir un minuto guardado con 00:00 si el usuario cierra antes de completarse el salto inicial
        if !hasAppliedInitialSeek && pendingSeekMs > 4_000 && currentSeconds < 15 {
            return
        }
        let posMs = Int64(currentSeconds * 1000)
        let durMs = Int64(totalSeconds * 1000)

        await MediaRepository.shared.saveDetailedProgress(
            mediaId: payload.mediaId,
            title: payload.title,
            posterUrl: payload.posterUrl ?? "",
            videoUrl: payload.videoUrl,
            mediaType: payload.mediaType,
            positionMs: posMs,
            durationMs: durMs,
            season: payload.seasonNumber,
            episode: payload.episodeNumber
        )

        if currentSeconds / totalSeconds >= 0.92 {
            let watchedTitle = payload.seriesTitle ?? payload.title
            try? await MediaRepository.shared.markAsWatched(
                item: MediaItem(
                    id: payload.mediaId,
                    title: watchedTitle,
                    type: payload.mediaType,
                    posterUrl: payload.posterUrl,
                    link: payload.mediaId
                )
            )
        }
        if refreshHome {
            await HomeState.shared.refreshContinueWatching()
        }
    }

    /**
     * Detiene el temporizador de sincronización y VLCMediaPlayer, libera el renderer Cast y desvincula el delegado al cerrar.
     */
    func cleanup() {
        syncTimer?.invalidate()
        syncTimer = nil
        resumeBannerTask?.cancel()
        resumeBannerTask = nil
        mediaPlayer.stop()
        mediaPlayer.setRendererItem(nil)
        mediaPlayer.delegate = nil
    }
}

extension VLCPlayerViewModel: VLCMediaPlayerDelegate {
    /**
     * Delegado Objective-C de VLCKit invocado cuando cambia el estado del reproductor (playing, paused, opening, error, ended).
     *
     * @param aNotification Notificación VLCMediaPlayerStateChanged emitida por libvlc.
     */
    @objc nonisolated func mediaPlayerStateChanged(_ aNotification: Notification) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            switch self.mediaPlayer.state {
            case .playing:
                self.isPlaying = true
                self.hasStartedPlayback = true
                self.isBuffering = false
                self.stallTicks = 0
                if let lengthMs = self.mediaPlayer.media?.length.intValue, lengthMs > 0 {
                    self.totalSeconds = Double(lengthMs) / 1000.0
                    self.applyPendingSeekIfNeeded(currentTimeMs: self.mediaPlayer.time.intValue, totalDurationMs: lengthMs)
                }
            case .paused:
                self.isPlaying = false
                self.isBuffering = false
            case .opening:
                self.isBuffering = true
            case .buffering:
                // Solo mostrar spinner si aún no ha arrancado el vídeo
                if !self.hasStartedPlayback {
                    self.isBuffering = true
                }
            case .error:
                self.currentUrlIndex += 1
                if self.currentUrlIndex < self.candidateUrls.count {
                    self.loadCurrentUrl()
                } else {
                    self.isBuffering = false
                    self.isPlaying = false
                    self.errorMessage = "Error al reproducir el stream en VLC."
                }
            case .ended, .stopped:
                self.isPlaying = false
                self.isBuffering = false
            @unknown default:
                break
            }
        }
    }

    /**
     * Delegado Objective-C de VLCKit invocado al avanzar el reloj de reproducción para actualizar tiempo actual y duración total.
     *
     * @param aNotification Notificación VLCMediaPlayerTimeChanged emitida por libvlc.
     */
    @objc nonisolated func mediaPlayerTimeChanged(_ aNotification: Notification) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let curMs = self.mediaPlayer.time.intValue
            let lengthMs = self.mediaPlayer.media?.length.intValue ?? 0
            let remainingMs = abs(self.mediaPlayer.remainingTime?.intValue ?? 0)

            if curMs >= 0 {
                let waitingForInitialJump = !self.hasAppliedInitialSeek && self.pendingSeekMs > 4_000 && Int64(curMs) < self.pendingSeekMs - 15_000
                if !waitingForInitialJump {
                    self.currentSeconds = Double(curMs) / 1000.0
                }
                if curMs > 0 {
                    self.hasStartedPlayback = true
                    self.isPlaying = self.mediaPlayer.isPlaying
                    self.isBuffering = false
                    self.lastObservedTimeMs = curMs
                    self.stallTicks = 0
                }
            }
            let effectiveDurMs: Int32 = lengthMs > 0 ? lengthMs : (curMs > 0 && remainingMs > 0 ? curMs + remainingMs : 0)
            if effectiveDurMs > 0 {
                self.totalSeconds = Double(effectiveDurMs) / 1000.0
            }
            self.applyPendingSeekIfNeeded(currentTimeMs: curMs, totalDurationMs: effectiveDurMs)
        }
    }
}
