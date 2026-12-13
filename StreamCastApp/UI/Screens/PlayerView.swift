import SwiftUI
import UIKit
import VLCKitSPM

struct PlayerView: View {
    let payload: PlayerLaunchPayload

    @Environment(\.dismiss) private var dismiss
    @StateObject private var controller = VLCPlayerViewModel()
    @State private var showTracksSheet = false
    @State private var showControls = true
    @State private var isDraggingSlider = false
    @State private var sliderPosition: Double = 0

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VLCVideoSurfaceView(player: controller.mediaPlayer)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showControls.toggle()
                    }
                }

            if controller.isBuffering {
                ProgressView()
                    .scaleEffect(1.4)
                    .tint(.primaryAccentBright)
            }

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

            if showControls && controller.errorMessage == nil {
                VStack {
                    // Barra superior
                    HStack {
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

                        Text(payload.title)
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                            .lineLimit(1)

                        Spacer()

                        Button {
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

                        AirPlayButton()
                            .frame(width: 32, height: 32)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)

                    Spacer()

                    // Controles centrales
                    HStack(spacing: 42) {
                        Button { controller.seekBy(seconds: -10) } label: {
                            Image(systemName: "gobackward.10")
                                .font(.system(size: 32))
                                .foregroundStyle(.white)
                        }

                        Button { controller.togglePlayPause() } label: {
                            Image(systemName: controller.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                                .font(.system(size: 56))
                                .foregroundStyle(.white)
                        }

                        Button { controller.seekBy(seconds: 10) } label: {
                            Image(systemName: "goforward.10")
                                .font(.system(size: 32))
                                .foregroundStyle(.white)
                        }
                    }

                    Spacer()

                    // Barra inferior de progreso
                    VStack(spacing: 6) {
                        Slider(
                            value: Binding(
                                get: { isDraggingSlider ? sliderPosition : controller.currentSeconds },
                                set: { sliderPosition = $0 }
                            ),
                            in: 0...max(controller.totalSeconds, 1),
                            onEditingChanged: { editing in
                                isDraggingSlider = editing
                                if !editing {
                                    controller.seekTo(seconds: sliderPosition)
                                }
                            }
                        )
                        .tint(.primaryAccentBright)

                        HStack {
                            Text(formatTime(isDraggingSlider ? sliderPosition : controller.currentSeconds))
                            Spacer()
                            Text(formatTime(controller.totalSeconds))
                        }
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(Color.textSecondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                }
                .background(
                    LinearGradient(
                        colors: [Color.black.opacity(0.65), .clear, Color.black.opacity(0.75)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .allowsHitTesting(false)
                )
            }
        }
        .sheet(isPresented: $showTracksSheet) {
            AudioSubtitlesSheet(
                audioTracks: controller.audioTracks,
                subtitleTracks: controller.subtitleTracks,
                onSelectAudio: { controller.selectAudio($0) },
                onSelectSubtitle: { controller.selectSubtitle($0) }
            )
        }
        .onAppear {
            controller.start(payload: payload)
        }
        .onDisappear {
            Task { await controller.saveProgress(payload: payload) }
            controller.cleanup()
        }
    }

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

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .black
        player.drawable = view
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        if (player.drawable as? UIView) !== uiView {
            player.drawable = uiView
        }
    }
}

@MainActor
private final class VLCPlayerViewModel: NSObject, ObservableObject {
    let mediaPlayer = VLCMediaPlayer()

    @Published var isPlaying = false
    @Published var isBuffering = true
    @Published var errorMessage: String? = nil
    @Published var currentSeconds: Double = 0
    @Published var totalSeconds: Double = 0
    @Published var audioTracks: [PlayerTrackOption] = []
    @Published var subtitleTracks: [PlayerTrackOption] = []

    private var candidateUrls: [String] = []
    private var currentUrlIndex = 0
    private var pendingSeekMs: Int64 = 0

    override init() {
        super.init()
        mediaPlayer.delegate = self
    }

    func start(payload: PlayerLaunchPayload) {
        candidateUrls = [payload.videoUrl] + payload.alternativeUrls
        currentUrlIndex = 0
        pendingSeekMs = payload.startPositionMs
        loadCurrentUrl()
    }

    private func loadCurrentUrl() {
        guard currentUrlIndex < candidateUrls.count,
              let url = URL(string: candidateUrls[currentUrlIndex]) else {
            errorMessage = "No se pudo reproducir el vídeo desde ninguna fuente."
            isBuffering = false
            return
        }

        isBuffering = true
        errorMessage = nil

        let media = VLCMedia(url: url)
        media.addOption("--network-caching=1500")
        mediaPlayer.media = media
        mediaPlayer.play()
    }

    func togglePlayPause() {
        if mediaPlayer.isPlaying {
            mediaPlayer.pause()
        } else {
            mediaPlayer.play()
        }
    }

    func seekBy(seconds: Double) {
        let target = max(0, min(totalSeconds, currentSeconds + seconds))
        seekTo(seconds: target)
    }

    func seekTo(seconds: Double) {
        guard totalSeconds > 0 else { return }
        let position = Float(seconds / totalSeconds)
        mediaPlayer.position = min(1.0, max(0.0, position))
        currentSeconds = seconds
    }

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

    func selectAudio(_ track: PlayerTrackOption) {
        mediaPlayer.currentAudioTrackIndex = track.trackIndex
    }

    func selectSubtitle(_ track: PlayerTrackOption?) {
        mediaPlayer.currentVideoSubTitleIndex = track?.trackIndex ?? -1
    }

    func saveProgress(payload: PlayerLaunchPayload) async {
        guard totalSeconds > 0 else { return }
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

        if currentSeconds / totalSeconds >= 0.90 {
            await MediaRepository.shared.markAsWatched(
                item: MediaItem(
                    id: payload.mediaId,
                    title: payload.title,
                    type: payload.mediaType,
                    posterUrl: payload.posterUrl
                )
            )
        }
    }

    func cleanup() {
        mediaPlayer.stop()
        mediaPlayer.delegate = nil
    }
}

extension VLCPlayerViewModel: VLCMediaPlayerDelegate {
    nonisolated func mediaPlayerStateChanged(_ aNotification: Notification) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            switch self.mediaPlayer.state {
            case .playing:
                self.isPlaying = true
                self.isBuffering = false
                if self.pendingSeekMs > 5000, let lengthMs = self.mediaPlayer.media?.length.intValue, lengthMs > 0 {
                    let ratio = Float(self.pendingSeekMs) / Float(lengthMs)
                    self.mediaPlayer.position = min(0.99, max(0.0, ratio))
                    self.pendingSeekMs = 0
                }
            case .paused:
                self.isPlaying = false
                self.isBuffering = false
            case .buffering, .opening:
                self.isBuffering = true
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

    nonisolated func mediaPlayerTimeChanged(_ aNotification: Notification) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            let curMs = Double(self.mediaPlayer.time.intValue)
            let durMs = Double(self.mediaPlayer.media?.length.intValue ?? 0)
            if curMs >= 0 { self.currentSeconds = curMs / 1000.0 }
            if durMs > 0 { self.totalSeconds = durMs / 1000.0 }
        }
    }
}
