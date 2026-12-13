import SwiftUI
import AVKit

struct PlayerView: View {
    let payload: PlayerLaunchPayload

    @Environment(\.dismiss) private var dismiss
    @StateObject private var controller = PlayerViewModel()
    @State private var showTracksSheet = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player = controller.player {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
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

            // Barra superior superpuesta
            VStack {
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
                            .background(Color.black.opacity(0.5))
                            .clipShape(Circle())
                    }

                    AirPlayButton()
                        .frame(width: 32, height: 32)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)

                Spacer()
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
}

@MainActor
private final class PlayerViewModel: ObservableObject {
    @Published var player: AVPlayer? = nil
    @Published var isBuffering = true
    @Published var errorMessage: String? = nil
    @Published var audioTracks: [PlayerTrackOption] = []
    @Published var subtitleTracks: [PlayerTrackOption] = []

    private var candidateUrls: [String] = []
    private var currentUrlIndex = 0
    private var statusObserver: NSKeyValueObservation?
    private var timeObserver: Any?

    func start(payload: PlayerLaunchPayload) {
        candidateUrls = [payload.videoUrl] + payload.alternativeUrls
        currentUrlIndex = 0
        loadCurrentUrl(startMs: payload.startPositionMs)
    }

    private func loadCurrentUrl(startMs: Int64) {
        guard currentUrlIndex < candidateUrls.count,
              let url = URL(string: candidateUrls[currentUrlIndex]) else {
            errorMessage = "No se pudo reproducir el vídeo desde ninguna fuente."
            isBuffering = false
            return
        }

        isBuffering = true
        errorMessage = nil

        let item = AVPlayerItem(url: url)
        let avPlayer = AVPlayer(playerItem: item)
        self.player = avPlayer

        statusObserver = item.observe(\.status, options: [.new]) { [weak self] playerItem, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch playerItem.status {
                case .readyToPlay:
                    self.isBuffering = false
                    if startMs > 0 {
                        let target = CMTime(value: startMs, timescale: 1000)
                        await avPlayer.seek(to: target)
                    }
                    avPlayer.play()
                case .failed:
                    self.currentUrlIndex += 1
                    if self.currentUrlIndex < self.candidateUrls.count {
                        self.loadCurrentUrl(startMs: startMs)
                    } else {
                        self.isBuffering = false
                        self.errorMessage = playerItem.error?.localizedDescription ?? "Error al cargar el stream."
                    }
                default:
                    break
                }
            }
        }
    }

    func loadTrackOptions() {
        guard let item = player?.currentItem else { return }
        let asset = item.asset

        Task {
            if let audioGroup = try? await asset.loadMediaSelectionGroup(for: .audible) {
                let selected = item.currentMediaSelection.selectedMediaOption(in: audioGroup)
                self.audioTracks = audioGroup.options.enumerated().map { idx, opt in
                    PlayerTrackOption(
                        id: "aud_\(idx)",
                        name: opt.displayName,
                        option: opt,
                        isSelected: opt == selected
                    )
                }
            }

            if let subGroup = try? await asset.loadMediaSelectionGroup(for: .legible) {
                let selected = item.currentMediaSelection.selectedMediaOption(in: subGroup)
                self.subtitleTracks = subGroup.options.enumerated().map { idx, opt in
                    PlayerTrackOption(
                        id: "sub_\(idx)",
                        name: opt.displayName,
                        option: opt,
                        isSelected: opt == selected
                    )
                }
            }
        }
    }

    func selectAudio(_ track: PlayerTrackOption) {
        guard let item = player?.currentItem, let option = track.option else { return }
        Task {
            if let group = try? await item.asset.loadMediaSelectionGroup(for: .audible) {
                item.select(option, in: group)
            }
        }
    }

    func selectSubtitle(_ track: PlayerTrackOption?) {
        guard let item = player?.currentItem else { return }
        Task {
            if let group = try? await item.asset.loadMediaSelectionGroup(for: .legible) {
                item.select(track?.option, in: group)
            }
        }
    }

    func saveProgress(payload: PlayerLaunchPayload) async {
        guard let item = player?.currentItem else { return }
        let posSec = CMTimeGetSeconds(item.currentTime())
        let durSec = CMTimeGetSeconds(item.duration)
        guard posSec.isFinite, durSec.isFinite, durSec > 0 else { return }

        let posMs = Int64(posSec * 1000)
        let durMs = Int64(durSec * 1000)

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

        if posSec / durSec >= 0.90 {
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
        statusObserver?.invalidate()
        statusObserver = nil
        if let timeObserver {
            player?.removeTimeObserver(timeObserver)
            self.timeObserver = nil
        }
        player?.pause()
        player = nil
    }
}
