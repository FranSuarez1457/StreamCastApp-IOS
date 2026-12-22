import UIKit
import AVFoundation

/// Delegado de UIApplication que integra bloqueo de orientación, sesión de audio para PiP y descargas en segundo plano.
final class DelegadoAplicacion: NSObject, UIApplicationDelegate {
    /**
     * Configura la categoría de sesión de audio `.playback` al iniciar la aplicación (requisito de iOS para PiP y reproducción).
     *
     * @param application Instancia principal UIApplication.
     * @param launchOptions Diccionario opcional de opciones de arranque.
     * @return true para indicar inicialización correcta.
     */
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        let sesionAudio = AVAudioSession.sharedInstance()
        try? sesionAudio.setCategory(.playback, mode: .moviePlayback, options: [.allowAirPlay])
        try? sesionAudio.setActive(true)
        _ = GestorNotificacionesDescargas.compartido
        _ = GestorPermisoAlmacenamiento.compartido
        _ = GestorPermisoRedLocal.compartido
        return true
    }

    /**
     * Devuelve la máscara de orientaciones permitidas gestionada por GestorOrientacion.
     *
     * @param application Instancia principal UIApplication.
     * @param window Ventana actual solicitando las orientaciones soportadas.
     * @return Máscara UIInterfaceOrientationMask activa (.landscape en reproductor o .allButUpsideDown en el resto).
     */
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        GestorOrientacion.mascaraPermitida
    }

    /**
     * Entrega al gestor de descargas el manejador de finalización cuando iOS despierta la app tras descargas en segundo plano.
     *
     * @param application Instancia principal UIApplication.
     * @param identifier Identificador de la URLSession en segundo plano.
     * @param completionHandler Bloque del sistema a invocar una vez procesados todos los eventos de descarga.
     */
    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        Task { @MainActor in
            GestorDescargas.compartido.registrarManejadorEventosFondo(identificador: identifier, manejador: completionHandler)
        }
    }
}
