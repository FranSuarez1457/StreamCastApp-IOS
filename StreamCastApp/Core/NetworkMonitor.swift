import Foundation
import Network
import Combine

@MainActor
final class NetworkMonitor: ObservableObject {
    static let shared = NetworkMonitor()

    @Published private(set) var isConnected: Bool = true
    let networkRestored = PassthroughSubject<Void, Never>()

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "com.streamcastapp.networkmonitor")
    private var wasOffline = false

    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            Task { @MainActor [weak self] in
                guard let self else { return }
                let previous = self.isConnected
                self.isConnected = online
                if !previous && online && self.wasOffline {
                    self.networkRestored.send()
                }
                self.wasOffline = !online
            }
        }
        monitor.start(queue: queue)
    }
}
