import Foundation
import UIKit

/// Estado normalizado de cualquier permiso nativo del sistema en iOS.
enum EstadoPermisoSistema: String {
    case noDeterminado
    case autorizado
    case denegado
}

/// Resultado de comprobar un permiso justo antes de ejecutar una acción protegida (por ejemplo, descargar o emitir).
enum ResultadoVerificacionPermiso {
    case concedido
    case denegadoEnPopup
    case bloqueadoEnSistema
    case desactivadoEnPerfil
}

/// Clase base reutilizable para todos los gestores de permisos nativos de iOS (Notificaciones, Almacenamiento y Red Local).
/// Centraliza el ciclo de vida común: consulta al sistema, solicitud de popup nativo, preferencia en UserDefaults,
/// sincronización tras volver de Ajustes de iOS, verificación previa a acciones y apertura de Ajustes.
@MainActor
class GestorPermisoBase: NSObject, ObservableObject {
    let preferencias = UserDefaults.standard
    private let clavePreferenciaActiva: String
    private let claveDialogoMostrado: String

    @Published var preferenciaActiva: Bool
    @Published private(set) var estadoPermisoSistema: EstadoPermisoSistema = .noDeterminado
    @Published var dialogoPreferenciaMostrado: Bool

    /// Permite simular estados del sistema exclusivamente en pruebas unitarias automatizadas.
    private var estadoSimuladoPruebas: EstadoPermisoSistema? = nil

    /**
     * Inicializa el gestor base restaurando las preferencias guardadas y consultando opcionalmente el estado actual en iOS.
     *
     * @param clavePreferenciaActiva Clave UserDefaults para el interruptor de preferencia de la app.
     * @param claveDialogoMostrado Clave UserDefaults para recordar si ya se mostró el diálogo inicial.
     * @param consultarAlIniciar Si es true, sincroniza el estado con iOS de forma asíncrona tras inicializar.
     */
    init(clavePreferenciaActiva: String, claveDialogoMostrado: String, consultarAlIniciar: Bool = true) {
        self.clavePreferenciaActiva = clavePreferenciaActiva
        self.claveDialogoMostrado = claveDialogoMostrado

        let tieneValor = preferencias.object(forKey: clavePreferenciaActiva) != nil
        self.preferenciaActiva = tieneValor ? preferencias.bool(forKey: clavePreferenciaActiva) : true
        self.dialogoPreferenciaMostrado = preferencias.bool(forKey: claveDialogoMostrado)
        super.init()

        if consultarAlIniciar {
            Task { await self.actualizarEstadoPermiso() }
        }
    }

    /**
     * Estado efectivo del permiso en iOS (real o simulado durante tests unitarios).
     */
    var estadoSistemaEfectivo: EstadoPermisoSistema {
        estadoSimuladoPruebas ?? estadoPermisoSistema
    }

    /**
     * Indica si el sistema operativo iOS tiene autorizado este permiso.
     */
    var estaAutorizadoEnSistema: Bool {
        estadoSistemaEfectivo == .autorizado
    }

    /**
     * Indica si el permiso fue denegado o restringido en iOS y requiere abrir Ajustes de iOS.
     */
    var estaDenegadoEnSistema: Bool {
        estadoSistemaEfectivo == .denegado
    }

    /**
     * Indica si el permiso está autorizado en iOS y activado en las preferencias de la app.
     */
    var estaConcedido: Bool {
        estaAutorizadoEnSistema && preferenciaActiva
    }

    /**
     * Consulta en la API nativa de iOS el estado actual de autorización (debe sobrescribirse en cada subclase).
     *
     * @return Estado normalizado EstadoPermisoSistema devuelto por iOS.
     */
    func consultarEstadoSistema() async -> EstadoPermisoSistema {
        .noDeterminado
    }

    /**
     * Solicita la autorización nativa en iOS lanzando el popup del sistema (debe sobrescribirse en cada subclase).
     *
     * @return Estado normalizado EstadoPermisoSistema tras responder el usuario al popup.
     */
    func solicitarAutorizacionSistema() async -> EstadoPermisoSistema {
        .denegado
    }

    /**
     * Hook opcional invocado cuando el permiso se revoca en iOS o el usuario lo desactiva en Perfil.
     */
    func alRevocarODesactivar() {}

    /**
     * Sincroniza el estado real del permiso desde iOS.
     * Si el usuario reactivó el permiso en Ajustes tras haberlo denegado, reactiva automáticamente la preferencia.
     */
    func actualizarEstadoPermiso() async {
        guard estadoSimuladoPruebas == nil else { return }
        let anterior = estadoPermisoSistema
        let actual = await consultarEstadoSistema()
        estadoPermisoSistema = actual

        if anterior == .denegado && actual == .autorizado {
            guardarPreferencia(true)
        } else if actual == .denegado {
            guardarPreferencia(false)
            alRevocarODesactivar()
        }
    }

    /**
     * Solicita el permiso nativo de iOS (lanzando el popup del sistema si procede) y guarda la preferencia según el resultado.
     *
     * @return true si el permiso quedó autorizado; false en caso contrario.
     */
    @discardableResult
    func solicitarPermisoYActivar() async -> Bool {
        marcarDialogoInicialMostrado()
        if let simulado = estadoSimuladoPruebas {
            let concedido = (simulado == .autorizado)
            guardarPreferencia(concedido)
            if !concedido { alRevocarODesactivar() }
            return concedido
        }

        let resultado = await solicitarAutorizacionSistema()
        estadoPermisoSistema = resultado
        let concedido = (resultado == .autorizado)
        guardarPreferencia(concedido)
        if !concedido {
            alRevocarODesactivar()
        }
        return concedido
    }

    /**
     * Activa o desactiva la preferencia del permiso desde Perfil o una pantalla protegida,
     * lanzando el popup nativo de iOS automáticamente si aún no se había preguntado.
     *
     * @param activa true para activar/solicitar el permiso; false para desactivarlo en la app.
     */
    func establecerPreferencia(_ activa: Bool) async {
        marcarDialogoInicialMostrado()
        if activa {
            await actualizarEstadoPermiso()
            if estadoSistemaEfectivo == .noDeterminado {
                _ = await solicitarPermisoYActivar()
                return
            }
            if estaDenegadoEnSistema {
                guardarPreferencia(false)
                alRevocarODesactivar()
                return
            }
        } else {
            alRevocarODesactivar()
        }
        guardarPreferencia(activa)
    }

    /**
     * Verifica el permiso antes de ejecutar una acción protegida, lanzando el popup nativo si aún está sin determinar.
     *
     * @return ResultadoVerificacionPermiso indicando si se puede continuar o qué alerta debe mostrarse.
     */
    func verificarParaAccion() async -> ResultadoVerificacionPermiso {
        await actualizarEstadoPermiso()
        if estaConcedido {
            return .concedido
        }
        if estadoSistemaEfectivo == .noDeterminado {
            let concedido = await solicitarPermisoYActivar()
            return concedido ? .concedido : .denegadoEnPopup
        }
        return estaDenegadoEnSistema ? .bloqueadoEnSistema : .desactivadoEnPerfil
    }

    /**
     * Sincroniza el permiso al entrar en una pantalla protegida y lanza el popup nativo si nunca se solicitó.
     *
     * @return true si el permiso quedó concedido; false en caso contrario.
     */
    @discardableResult
    func asegurarParaPantalla() async -> Bool {
        await actualizarEstadoPermiso()
        if estadoSistemaEfectivo == .noDeterminado {
            return await solicitarPermisoYActivar()
        }
        return estaConcedido
    }

    /**
     * Registra que ya se presentó el diálogo inicial de este permiso al usuario.
     */
    func marcarDialogoInicialMostrado() {
        dialogoPreferenciaMostrado = true
        preferencias.set(true, forKey: claveDialogoMostrado)
    }

    /**
     * Abre la pantalla de Ajustes de iOS de StreamCast para que el usuario reactive permisos denegados.
     */
    func abrirAjustesSistema() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    /**
     * Simula permiso concedido por iOS exclusivamente para pruebas unitarias automatizadas.
     */
    func concederParaPruebas() {
        objectWillChange.send()
        estadoSimuladoPruebas = .autorizado
        preferenciaActiva = true
    }

    /**
     * Simula permiso denegado por iOS exclusivamente para pruebas unitarias automatizadas.
     */
    func denegarParaPruebas() {
        objectWillChange.send()
        estadoSimuladoPruebas = .denegado
        preferenciaActiva = false
    }

    /**
     * Restaura la lectura real del permiso de iOS tras finalizar una prueba unitaria.
     */
    func restablecerParaPruebas() {
        objectWillChange.send()
        estadoSimuladoPruebas = nil
        Task { await self.actualizarEstadoPermiso() }
    }

    /**
     * Persiste la preferencia en memoria y UserDefaults.
     */
    private func guardarPreferencia(_ activa: Bool) {
        preferenciaActiva = activa
        preferencias.set(activa, forKey: clavePreferenciaActiva)
    }

    /**
     * Sincroniza simultáneamente el estado de los tres permisos nativos de la aplicación (Notificaciones, Almacenamiento y Red Local).
     */
    static func actualizarTodos() async {
        await GestorNotificacionesDescargas.compartido.actualizarEstadoPermiso()
        await GestorPermisoAlmacenamiento.compartido.actualizarEstadoPermiso()
        await GestorPermisoRedLocal.compartido.actualizarEstadoPermiso()
    }
}
