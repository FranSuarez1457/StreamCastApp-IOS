import Foundation
import UserNotifications

/// Gestor de notificaciones locales (UserNotifications) para avisar al finalizar o fallar una descarga offline.
/// Reutiliza el ciclo de vida común de permisos de `GestorPermisoBase`.
@MainActor
final class GestorNotificacionesDescargas: GestorPermisoBase {
    static let compartido = GestorNotificacionesDescargas()

    private init() {
        super.init(
            clavePreferenciaActiva: "streamcast_notificaciones_descargas_activas",
            claveDialogoMostrado: "streamcast_dialogo_notificaciones_mostrado"
        )
        UNUserNotificationCenter.current().delegate = self
    }

    override func consultarEstadoSistema() async -> EstadoPermisoSistema {
        let ajustes = await UNUserNotificationCenter.current().notificationSettings()
        switch ajustes.authorizationStatus {
        case .notDetermined:
            return .noDeterminado
        case .authorized, .provisional, .ephemeral:
            return .autorizado
        case .denied:
            return .denegado
        @unknown default:
            return .denegado
        }
    }

    override func solicitarAutorizacionSistema() async -> EstadoPermisoSistema {
        do {
            let concedido = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
            return concedido ? .autorizado : .denegado
        } catch {
            return await consultarEstadoSistema()
        }
    }

    /**
     * Programa una notificación local inmediata indicando que una película o episodio terminó de descargarse.
     *
     * @param titulo Nombre visible del contenido recién descargado.
     */
    func notificarDescargaCompletada(titulo: String) {
        enviarNotificacion(
            prefijo: "descarga_ok",
            titulo: GestorIdioma.compartido.texto("Descarga completada"),
            cuerpo: GestorIdioma.compartido.texto("notificacion_descarga_ok_cuerpo", titulo)
        )
    }

    /**
     * Programa una notificación local informando que una descarga offline se interrumpió con error.
     *
     * @param titulo Nombre visible del contenido cuya descarga falló.
     */
    func notificarDescargaFallida(titulo: String) {
        enviarNotificacion(
            prefijo: "descarga_err",
            titulo: GestorIdioma.compartido.texto("Error en la descarga"),
            cuerpo: GestorIdioma.compartido.texto("notificacion_descarga_err_cuerpo", titulo)
        )
    }

    /**
     * Construye y encola una notificación local inmediata reutilizando la misma configuración para avisos de éxito y error.
     */
    private func enviarNotificacion(prefijo: String, titulo: String, cuerpo: String) {
        guard estaConcedido else { return }
        let contenido = UNMutableNotificationContent()
        contenido.title = titulo
        contenido.body = cuerpo
        contenido.sound = .default

        let peticion = UNNotificationRequest(
            identifier: "\(prefijo)_\(UUID().uuidString)",
            content: contenido,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 0.4, repeats: false)
        )
        UNUserNotificationCenter.current().add(peticion)
    }
}

extension GestorNotificacionesDescargas: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}
