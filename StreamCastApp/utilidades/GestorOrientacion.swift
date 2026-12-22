import UIKit

/// Controlador global de orientación de pantalla que bloquea en horizontal durante la reproducción de vídeo y restaura al salir.
@MainActor
final class GestorOrientacion {
    static let compartido = GestorOrientacion()

    /// Máscara de orientaciones permitidas consultada por DelegadoAplicacion.
    nonisolated(unsafe) static var mascaraPermitida: UIInterfaceOrientationMask = .allButUpsideDown

    /**
     * Inicializador privado para garantizar el acceso centralizado mediante GestorOrientacion.compartido.
     */
    private init() {}

    /**
     * Bloquea la interfaz en orientación horizontal (sensor landscape) solicitando la actualización geométrica a iOS.
     */
    func bloquearHorizontal() {
        Self.mascaraPermitida = .landscape
        solicitarActualizacionOrientacion(.landscape)
    }

    /**
     * Restaura las orientaciones estándar de la aplicación (vertical y horizontal) al cerrar el reproductor.
     */
    func restaurarOrientacion() {
        Self.mascaraPermitida = .allButUpsideDown
        solicitarActualizacionOrientacion(.portrait)
    }

    /**
     * Aplica la máscara solicitada sobre todas las escenas de ventana activas de UIKit (iOS 16+).
     *
     * @param mascara Máscara UIInterfaceOrientationMask a solicitar al sistema.
     */
    private func solicitarActualizacionOrientacion(_ mascara: UIInterfaceOrientationMask) {
        for escena in UIApplication.shared.connectedScenes {
            guard let escenaVentana = escena as? UIWindowScene else { continue }
            for ventana in escenaVentana.windows {
                ventana.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
            }
            let preferencias = UIWindowScene.GeometryPreferences.iOS(interfaceOrientations: mascara)
            escenaVentana.requestGeometryUpdate(preferencias) { _ in }
        }
    }
}
