import Foundation
import Network
import Combine

/// Monitor singleton que detecta cambios de conectividad a Internet y notifica cuando se recupera la red.
@MainActor
final class MonitorRed: ObservableObject {
    static let compartido = MonitorRed()

    @Published private(set) var estaConectado: Bool = true
    let redRestaurada = PassthroughSubject<Void, Never>()

    private let monitor = NWPathMonitor()
    private let cola = DispatchQueue(label: "com.streamcast.monitorred")
    private var estabaDesconectado = false

    /**
     * Inicializa el monitor de red NWPathMonitor en una cola dedicada y avisa cuando vuelve la conexión.
     */
    private init() {
        monitor.pathUpdateHandler = { [weak self] ruta in
            let conectado = ruta.status == .satisfied
            Task { @MainActor [weak self] in
                guard let self else { return }
                if conectado && self.estabaDesconectado {
                    self.redRestaurada.send()
                }
                self.estabaDesconectado = !conectado
                self.estaConectado = conectado
            }
        }
        monitor.start(queue: cola)
    }
}
