import Foundation
import AVFoundation
import VLCKitSPM

struct CastDevice: Identifiable, Equatable {
    let id: String
    let name: String
    let type: String
    let iconURI: String
    let rendererItem: VLCRendererItem

    /**
     * Compara dos dispositivos Cast por su identificador único.
     *
     * @param lhs Primer dispositivo CastDevice a comparar.
     * @param rhs Segundo dispositivo CastDevice a comparar.
     * @return true si ambos dispositivos comparten el mismo id; false en caso contrario.
     */
    static func == (lhs: CastDevice, rhs: CastDevice) -> Bool {
        lhs.id == rhs.id
    }
}

@MainActor
final class CastManager: NSObject, ObservableObject {
    static let shared = CastManager()

    @Published var castDevices: [CastDevice] = []
    @Published var activeCastDevice: CastDevice? = nil
    @Published var isSearching: Bool = false

    @Published var isExternalPlaybackActive: Bool = false
    @Published var connectedDeviceName: String? = nil
    @Published var isSelectorPresented: Bool = false

    private var discoverers: [VLCRendererDiscoverer] = []
    private var routeObserver: NSObjectProtocol?

    /**
     * Indica si actualmente hay un dispositivo Google Cast / Chromecast seleccionado para envío.
     *
     * @return true si existe un dispositivo Chromecast activo; false en caso contrario.
     */
    var isCastingToChromecast: Bool {
        activeCastDevice != nil
    }

    /**
     * Indica si la reproducción está siendo enviada a cualquier pantalla externa (Chromecast o AirPlay).
     *
     * @return true si Chromecast o AirPlay están activos; false si se reproduce en local.
     */
    var isAnyCastActive: Bool {
        activeCastDevice != nil || isExternalPlaybackActive
    }

    /**
     * Obtiene el nombre visible del dispositivo externo conectado actualmente (priorizando Chromecast sobre AirPlay).
     *
     * @return Nombre del televisor o dispositivo conectado, o nil si no hay conexión externa.
     */
    var activeDisplayName: String? {
        activeCastDevice?.name ?? connectedDeviceName
    }

    /**
     * Inicializa el singleton CastManager suscribiéndose a cambios de ruta de audio/AirPlay del sistema.
     */
    private override init() {
        super.init()
        routeObserver = NotificationCenter.default.addObserver(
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

    /**
     * Inicia la búsqueda en red local (mDNS/Bonjour) de dispositivos Google Cast / Chromecast mediante VLCKit.
     */
    func startDiscovery() {
        if !discoverers.isEmpty {
            isSearching = true
            return
        }
        isSearching = true

        var names: [String] = []
        if let listed = VLCRendererDiscoverer.list(), !listed.isEmpty {
            names = listed.map(\.name)
        }
        if names.isEmpty {
            names = ["Bonjour_renderer"]
        }

        for name in names {
            if let discoverer = VLCRendererDiscoverer(name: name) {
                discoverer.delegate = self
                if discoverer.start() {
                    discoverers.append(discoverer)
                }
            }
        }
    }

    /**
     * Reinicia por completo el descubrimiento de dispositivos Google Cast limpiando la lista previa.
     */
    func refreshDiscovery() {
        stopDiscovery()
        castDevices = activeCastDevice.map { [$0] } ?? []
        startDiscovery()
    }

    /**
     * Detiene todos los descubridores VLCRendererDiscoverer activos y libera sus delegados.
     */
    func stopDiscovery() {
        for discoverer in discoverers {
            discoverer.stop()
            discoverer.delegate = nil
        }
        discoverers.removeAll()
        isSearching = false
    }

    /**
     * Establece el dispositivo Google Cast activo hacia el cual se enviará la reproducción.
     *
     * @param device Dispositivo CastDevice seleccionado, o nil para volver a la reproducción local.
     */
    func selectDevice(_ device: CastDevice?) {
        activeCastDevice = device
    }

    /**
     * Desconecta la sesión activa de Google Cast / Chromecast y devuelve el vídeo al dispositivo local.
     */
    func disconnectChromecast() {
        activeCastDevice = nil
    }

    /**
     * Consulta la sesión de audio actual de iOS para detectar si existe una ruta AirPlay activa.
     */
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

    /**
     * Registra un dispositivo Chromecast descubierto en la lista publicada evitando duplicados.
     *
     * @param item Objeto VLCRendererItem reportado por VLCRendererDiscoverer.
     */
    private func addRendererItem(_ item: VLCRendererItem) {
        let deviceId = "\(item.type)::\(item.name)"
        let device = CastDevice(
            id: deviceId,
            name: item.name,
            type: item.type,
            iconURI: item.iconURI,
            rendererItem: item
        )
        if !castDevices.contains(where: { $0.id == deviceId }) {
            castDevices.append(device)
        }
    }

    /**
     * Elimina de la lista un dispositivo Chromecast que dejó de estar disponible en la red local.
     *
     * @param item Objeto VLCRendererItem desconectado o no disponible.
     */
    private func removeRendererItem(_ item: VLCRendererItem) {
        let deviceId = "\(item.type)::\(item.name)"
        castDevices.removeAll { $0.id == deviceId }
        if activeCastDevice?.id == deviceId {
            activeCastDevice = nil
        }
    }
}

extension CastManager: VLCRendererDiscovererDelegate {
    /**
     * Callback del delegado de VLCKit invocado cuando aparece un nuevo dispositivo Google Cast en la red.
     *
     * @param rendererDiscoverer Instancia del descubridor que detectó el dispositivo.
     * @param item Dispositivo VLCRendererItem recién descubierto.
     */
    @objc nonisolated func rendererDiscovererItemAdded(
        _ rendererDiscoverer: VLCRendererDiscoverer,
        item: VLCRendererItem
    ) {
        Task { @MainActor [weak self] in
            self?.addRendererItem(item)
        }
    }

    /**
     * Callback del delegado de VLCKit invocado cuando desaparece un dispositivo Google Cast de la red.
     *
     * @param rendererDiscoverer Instancia del descubridor que notificó la baja.
     * @param item Dispositivo VLCRendererItem eliminado.
     */
    @objc nonisolated func rendererDiscovererItemDeleted(
        _ rendererDiscoverer: VLCRendererDiscoverer,
        item: VLCRendererItem
    ) {
        Task { @MainActor [weak self] in
            self?.removeRendererItem(item)
        }
    }
}
