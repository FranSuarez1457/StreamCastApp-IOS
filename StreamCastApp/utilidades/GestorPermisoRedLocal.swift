import Foundation
import Network
import UIKit

/// Gestor del permiso nativo de red local en iOS (`NSLocalNetworkUsageDescription` + `NetService` / `NWBrowser` Bonjour).
/// Reutiliza el ciclo de vida común de permisos de `GestorPermisoBase`.
@MainActor
final class GestorPermisoRedLocal: GestorPermisoBase {
    static let compartido = GestorPermisoRedLocal()

    private let clavePermisoSolicitadoSistema = "streamcast_permiso_red_local_solicitado_sistema"
    private var tareaSondaActiva: Task<Bool, Never>? = nil

    private init() {
        let yaSolicitado = UserDefaults.standard.bool(forKey: clavePermisoSolicitadoSistema)
        super.init(
            clavePreferenciaActiva: "streamcast_permiso_red_local_activo",
            claveDialogoMostrado: "streamcast_dialogo_red_local_mostrado",
            consultarAlIniciar: yaSolicitado
        )
    }

    override func consultarEstadoSistema() async -> EstadoPermisoSistema {
        guard preferencias.bool(forKey: clavePermisoSolicitadoSistema) else {
            return .noDeterminado
        }
        return await ejecutarSondaRedLocal() ? .autorizado : .denegado
    }

    override func solicitarAutorizacionSistema() async -> EstadoPermisoSistema {
        preferencias.set(true, forKey: clavePermisoSolicitadoSistema)
        return await ejecutarSondaRedLocal() ? .autorizado : .denegado
    }

    override func alRevocarODesactivar() {
        GestorCast.compartido.detenerBusqueda()
    }

    /**
     * Ejecuta o reutiliza una sonda Bonjour (`NetService` + `NWBrowser`) para disparar/verificar el permiso real de red local en iOS.
     */
    private func ejecutarSondaRedLocal() async -> Bool {
        if let tareaExistente = tareaSondaActiva {
            return await tareaExistente.value
        }

        let tarea = Task<Bool, Never> {
            await withCheckedContinuation { continuacion in
                let sonda = SondaPermisoRedLocal()
                sonda.ejecutar { concedido in
                    continuacion.resume(returning: concedido)
                }
            }
        }
        tareaSondaActiva = tarea
        let resultado = await tarea.value
        tareaSondaActiva = nil
        return resultado
    }
}

/// Sonda oficial para iOS basada en `NetService` + `NWBrowser` sobre `_googlecast._tcp` (declarado en `NSBonjourServices`).
/// - Mantiene una autoreferencia explícita hasta completar para evitar liberación prematura por ARC.
/// - Ejecuta `NetService` sobre `RunLoop.main` para garantizar el disparo del popup nativo y la recepción de `netServiceDidPublish`.
/// - Pausa el temporizador mientras el diálogo nativo del sistema está visible (`willResignActive`/`didBecomeActive`).
@MainActor
private final class SondaPermisoRedLocal: NSObject, NetServiceDelegate {
    private var autoReferencia: SondaPermisoRedLocal?
    private var servicioRed: NetService?
    private var navegador: NWBrowser?
    private var temporizador: DispatchWorkItem?
    private var observadorInactivo: NSObjectProtocol?
    private var observadorActivo: NSObjectProtocol?
    private var popupSistemaVisible = false
    private var resuelto = false
    private var alCompletar: ((Bool) -> Void)?

    func ejecutar(completar: @escaping (Bool) -> Void) {
        autoReferencia = self
        alCompletar = completar

        observadorInactivo = NotificationCenter.default.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, !self.resuelto else { return }
                self.popupSistemaVisible = true
                self.temporizador?.cancel()
                self.temporizador = nil
            }
        }

        observadorActivo = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, !self.resuelto, self.popupSistemaVisible else { return }
                self.popupSistemaVisible = false
                self.reiniciarSondaBonjour()
                self.programarTimeout(segundos: 1.5)
            }
        }

        reiniciarSondaBonjour()
        programarTimeout(segundos: 1.8)
    }

    /**
     * Inicia `NetService` (publicación Bonjour en `local.`) y `NWBrowser` simultáneamente en el hilo principal
     * para disparar el diálogo nativo de iOS y detectar al instante la autorización.
     */
    private func reiniciarSondaBonjour() {
        detenerServiciosBonjour()

        let parametros = NWParameters()
        parametros.includePeerToPeer = true
        let browser = NWBrowser(for: .bonjour(type: "_googlecast._tcp", domain: "local."), using: parametros)
        navegador = browser

        browser.browseResultsChangedHandler = { [weak self] resultados, _ in
            guard !resultados.isEmpty else { return }
            Task { @MainActor [weak self] in
                self?.finalizar(concedido: true)
            }
        }

        browser.stateUpdateHandler = { _ in
            // No finalizamos en .waiting/.failed inmediatamente para no cancelar antes de que iOS muestre el popup nativo;
            // si realmente está denegado, el temporizador resolverá false de forma controlada.
        }

        let servicio = NetService(
            domain: "local.",
            type: "_googlecast._tcp.",
            name: "StreamCastAuth-\(Int.random(in: 1000...9999))",
            port: 1100
        )
        servicio.delegate = self
        servicio.schedule(in: .main, forMode: .common)
        servicioRed = servicio

        browser.start(queue: .main)
        servicio.publish()
    }

    private func detenerServiciosBonjour() {
        servicioRed?.delegate = nil
        servicioRed?.stop()
        servicioRed?.remove(from: .main, forMode: .common)
        servicioRed = nil

        navegador?.stateUpdateHandler = nil
        navegador?.browseResultsChangedHandler = nil
        navegador?.cancel()
        navegador = nil
    }

    private func programarTimeout(segundos: Double) {
        temporizador?.cancel()
        let trabajo = DispatchWorkItem { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, !self.resuelto, !self.popupSistemaVisible else { return }
                self.finalizar(concedido: false)
            }
        }
        temporizador = trabajo
        DispatchQueue.main.asyncAfter(deadline: .now() + segundos, execute: trabajo)
    }

    private func finalizar(concedido: Bool) {
        guard !resuelto else { return }
        resuelto = true

        temporizador?.cancel()
        temporizador = nil

        if let obs = observadorInactivo {
            NotificationCenter.default.removeObserver(obs)
            observadorInactivo = nil
        }
        if let obs = observadorActivo {
            NotificationCenter.default.removeObserver(obs)
            observadorActivo = nil
        }

        detenerServiciosBonjour()

        let callback = alCompletar
        alCompletar = nil
        autoReferencia = nil
        callback?(concedido)
    }

    nonisolated func netServiceDidPublish(_ sender: NetService) {
        Task { @MainActor [weak self] in
            self?.finalizar(concedido: true)
        }
    }

    nonisolated func netService(_ sender: NetService, didNotPublish errorDict: [String: NSNumber]) {
        // Dejamos que el temporizador (pausado mientras el popup nativo está visible) resuelva false si no se autoriza.
    }
}
