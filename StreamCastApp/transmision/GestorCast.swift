import Foundation
import AVFoundation
import VLCKitSPM

/// Representa un dispositivo Google Cast / Chromecast descubierto en la red local.
struct DispositivoCast: Identifiable, Hashable {
    let id: String
    let nombre: String
    let elementoRenderizador: VLCRendererItem

    /**
     * Compara dos dispositivos Cast por su identificador único.
     *
     * @param lhs Primer dispositivo a comparar.
     * @param rhs Segundo dispositivo a comparar.
     * @return true si ambos representan el mismo dispositivo.
     */
    static func == (lhs: DispositivoCast, rhs: DispositivoCast) -> Bool {
        lhs.id == rhs.id
    }

    /**
     * Genera el hash del dispositivo a partir de su identificador único.
     *
     * @param hasher Acumulador Hasher proporcionado por Swift.
     */
    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

/// Gestor centralizado para descubrir dispositivos Google Cast (VLCKit) y detectar rutas AirPlay.
@MainActor
final class GestorCast: NSObject, ObservableObject {
    static let compartido = GestorCast()

    @Published var dispositivosCast: [DispositivoCast] = []
    @Published var dispositivoCastActivo: DispositivoCast? = nil
    @Published var estaBuscando: Bool = false

    @Published var reproduccionExternaActiva: Bool = false
    @Published var nombreDispositivoConectado: String? = nil
    @Published var selectorPresentado: Bool = false

    private var descubridores: [VLCRendererDiscoverer] = []
    private var observadorRuta: NSObjectProtocol?

    /**
     * Indica si actualmente hay un dispositivo Google Cast / Chromecast seleccionado para envío.
     *
     * @return true si existe un dispositivo Chromecast activo; false en caso contrario.
     */
    var estaEmitiendoAChromecast: Bool {
        dispositivoCastActivo != nil
    }

    /**
     * Indica si la reproducción está siendo enviada a cualquier pantalla externa (Chromecast o AirPlay).
     *
     * @return true si Chromecast o AirPlay están activos; false si se reproduce en local.
     */
    var hayCastActivo: Bool {
        dispositivoCastActivo != nil || reproduccionExternaActiva
    }

    /**
     * Obtiene el nombre visible del dispositivo externo conectado actualmente (priorizando Chromecast sobre AirPlay).
     *
     * @return Nombre del televisor o dispositivo conectado, o nil si no hay conexión externa.
     */
    var nombreVisibleActivo: String? {
        dispositivoCastActivo?.nombre ?? nombreDispositivoConectado
    }

    /**
     * Inicializa el singleton GestorCast suscribiéndose a cambios de ruta de audio/AirPlay del sistema.
     */
    private override init() {
        super.init()
        observadorRuta = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.actualizarEstadoRuta()
            }
        }
        actualizarEstadoRuta()
    }

    /**
     * Inicia la búsqueda en red local (mDNS/Bonjour) de dispositivos Google Cast / Chromecast mediante VLCKit,
     * siempre que el usuario haya concedido el permiso de red local.
     */
    func iniciarBusqueda() {
        guard GestorPermisoRedLocal.compartido.estaConcedido else {
            detenerBusqueda()
            return
        }
        guard descubridores.isEmpty else {
            estaBuscando = true
            return
        }

        var nombresCandidatos: [String] = []
        if let descripciones = VLCRendererDiscoverer.list() {
            for desc in descripciones {
                if !nombresCandidatos.contains(desc.name) {
                    nombresCandidatos.append(desc.name)
                }
            }
        }
        if nombresCandidatos.isEmpty {
            nombresCandidatos = ["Bonjour_renderer", "microdns_renderer"]
        }

        estaBuscando = true
        for nombre in nombresCandidatos {
            if let descubridor = VLCRendererDiscoverer(name: nombre) {
                descubridor.delegate = self
                if descubridor.start() {
                    descubridores.append(descubridor)
                }
            }
        }
    }

    /**
     * Reinicia por completo el descubrimiento de dispositivos Google Cast limpiando la lista previa.
     */
    func reiniciarBusqueda() {
        detenerBusqueda()
        dispositivosCast = []
        iniciarBusqueda()
    }

    /**
     * Detiene todos los descubridores VLCRendererDiscoverer activos y libera sus delegados.
     */
    func detenerBusqueda() {
        for descubridor in descubridores {
            descubridor.stop()
            descubridor.delegate = nil
        }
        descubridores.removeAll()
        estaBuscando = false
    }

    /**
     * Establece el dispositivo Google Cast activo hacia el cual se enviará la reproducción.
     *
     * @param dispositivo Dispositivo DispositivoCast seleccionado por el usuario.
     */
    func seleccionarDispositivo(_ dispositivo: DispositivoCast) {
        dispositivoCastActivo = dispositivo
        nombreDispositivoConectado = dispositivo.nombre
        reproduccionExternaActiva = true
    }

    /**
     * Desconecta la sesión activa de Google Cast / Chromecast y devuelve el vídeo al dispositivo local.
     */
    func desconectarChromecast() {
        dispositivoCastActivo = nil
        actualizarEstadoRuta()
    }

    /**
     * Consulta la sesión de audio actual de iOS para detectar si existe una ruta AirPlay activa.
     */
    func actualizarEstadoRuta() {
        let salidas = AVAudioSession.sharedInstance().currentRoute.outputs
        if let salidaAirPlay = salidas.first(where: { $0.portType == .airPlay }) {
            reproduccionExternaActiva = true
            if dispositivoCastActivo == nil {
                nombreDispositivoConectado = salidaAirPlay.portName
            }
        } else {
            reproduccionExternaActiva = (dispositivoCastActivo != nil)
            nombreDispositivoConectado = dispositivoCastActivo?.nombre
        }
    }

    /**
     * Registra un dispositivo Chromecast descubierto en la lista publicada evitando duplicados.
     *
     * @param elemento Instancia VLCRendererItem descubierta en la red local.
     */
    fileprivate func agregarRenderizador(_ elemento: VLCRendererItem) {
        let nombre = elemento.name.isEmpty ? "Dispositivo Google Cast" : elemento.name
        let tipo = elemento.type
        let identificador = "\(nombre)_\(tipo)"
        let dispositivo = DispositivoCast(id: identificador, nombre: nombre, elementoRenderizador: elemento)

        if !dispositivosCast.contains(where: { $0.id == identificador }) {
            dispositivosCast.append(dispositivo)
        }
    }

    /**
     * Elimina de la lista un dispositivo Chromecast que dejó de estar disponible en la red local.
     *
     * @param elemento Instancia VLCRendererItem desconectada o desaparecida.
     */
    fileprivate func eliminarRenderizador(_ elemento: VLCRendererItem) {
        let identificador = "\(elemento.name.isEmpty ? "Dispositivo Google Cast" : elemento.name)_\(elemento.type)"
        dispositivosCast.removeAll { $0.id == identificador }
        if dispositivoCastActivo?.id == identificador {
            desconectarChromecast()
        }
    }
}

extension GestorCast: VLCRendererDiscovererDelegate {
    /**
     * Callback del delegado de VLCKit invocado cuando aparece un nuevo dispositivo Google Cast en la red.
     *
     * @param rendererDiscoverer Descubridor VLCRendererDiscoverer que detectó el dispositivo.
     * @param item Dispositivo VLCRendererItem recién encontrado.
     */
    @objc nonisolated func rendererDiscovererItemAdded(_ rendererDiscoverer: VLCRendererDiscoverer, item: VLCRendererItem) {
        Task { @MainActor in
            GestorCast.compartido.agregarRenderizador(item)
        }
    }

    /**
     * Callback del delegado de VLCKit invocado cuando desaparece un dispositivo Google Cast de la red.
     *
     * @param rendererDiscoverer Descubridor VLCRendererDiscoverer que notificó la baja.
     * @param item Dispositivo VLCRendererItem que dejó de estar disponible.
     */
    @objc nonisolated func rendererDiscovererItemDeleted(_ rendererDiscoverer: VLCRendererDiscoverer, item: VLCRendererItem) {
        Task { @MainActor in
            GestorCast.compartido.eliminarRenderizador(item)
        }
    }
}
