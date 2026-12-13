import Foundation
import AVFoundation

@MainActor
final class CastManager: ObservableObject {
    static let shared = CastManager()

    @Published var isExternalPlaybackActive: Bool = false
    @Published var connectedDeviceName: String? = nil
    @Published var isSelectorPresented: Bool = false

    private var observer: NSObjectProtocol?

    private init() {
        observer = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshRouteState()
            }
        }
        refreshRouteState()
    }

    func refreshRouteState() {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        if let airplay = outputs.first(where: { $0.portType == .airPlay }) {
            isExternalPlaybackActive = true
            connectedDeviceName = airplay.portName
        } else {
            isExternalPlaybackActive = false
            connectedDeviceName = nil
        }
    }
}
