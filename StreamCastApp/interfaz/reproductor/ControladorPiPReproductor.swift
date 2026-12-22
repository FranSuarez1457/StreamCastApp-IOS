import UIKit
import AVKit
import VLCKitSPM

/// Controlador nativo de Picture-in-Picture (PiP 16:9) compatible con la superficie drawable de VLCMediaPlayer en iOS 15+.
@MainActor
final class ControladorPiPReproductor: NSObject, ObservableObject {
    @Published private(set) var estaEnModoPiP = false
    @Published private(set) var pipDisponible = false

    private var controladorPiP: AVPictureInPictureController? = nil
    private var controladorContenidoPiP: AVPictureInPictureVideoCallViewController? = nil
    private weak var vistaOrigenLocal: UIView? = nil
    private weak var reproductorVLC: VLCMediaPlayer? = nil

    /**
     * Configura AVPictureInPictureController vinculando la superficie de vídeo local de VLC con una ventana flotante 16:9.
     *
     * @param vistaOrigen Vista UIView donde VLC renderiza normalmente a pantalla completa.
     * @param reproductor Instancia VLCMediaPlayer activa cuyo drawable se moverá al iniciar PiP.
     */
    func configurar(vistaOrigen: UIView, reproductor: VLCMediaPlayer) {
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            pipDisponible = false
            return
        }
        vistaOrigenLocal = vistaOrigen
        reproductorVLC = reproductor

        let vcPiP = AVPictureInPictureVideoCallViewController()
        vcPiP.preferredContentSize = CGSize(width: 1920, height: 1080)
        vcPiP.view.backgroundColor = .black

        let fuente = AVPictureInPictureController.ContentSource(
            activeVideoCallSourceView: vistaOrigen,
            contentViewController: vcPiP
        )
        let pip = AVPictureInPictureController(contentSource: fuente)
        pip.delegate = self
        pip.canStartPictureInPictureAutomaticallyFromInline = true

        controladorContenidoPiP = vcPiP
        controladorPiP = pip
        pipDisponible = true
    }

    /**
     * Inicia o detiene manualmente el modo Picture-in-Picture al pulsar el botón PiP de la barra superior.
     */
    func alternarPiP() {
        guard let controladorPiP else { return }
        if controladorPiP.isPictureInPictureActive {
            controladorPiP.stopPictureInPicture()
        } else if controladorPiP.isPictureInPicturePossible {
            controladorPiP.startPictureInPicture()
        }
    }

    /**
     * Detiene cualquier sesión PiP activa y restaura la superficie local antes de liberar recursos del reproductor.
     */
    func limpiar() {
        if controladorPiP?.isPictureInPictureActive == true {
            controladorPiP?.stopPictureInPicture()
        }
        if let vistaOrigenLocal {
            reproductorVLC?.drawable = vistaOrigenLocal
        }
        controladorPiP?.delegate = nil
        controladorPiP = nil
        controladorContenidoPiP = nil
        estaEnModoPiP = false
    }
}

extension ControladorPiPReproductor: AVPictureInPictureControllerDelegate {
    /**
     * Delegado invocado justo antes de entrar en PiP para transferir el drawable de VLC a la ventana flotante.
     *
     * @param pictureInPictureController Controlador AVPictureInPictureController del sistema.
     */
    nonisolated func pictureInPictureControllerWillStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor [weak self] in
            guard let self, let vistaPiP = self.controladorContenidoPiP?.view else { return }
            self.estaEnModoPiP = true
            self.reproductorVLC?.drawable = vistaPiP
        }
    }

    /**
     * Delegado invocado cuando finaliza el modo PiP para devolver el renderizado de VLC a la pantalla completa.
     *
     * @param pictureInPictureController Controlador AVPictureInPictureController del sistema.
     */
    nonisolated func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.estaEnModoPiP = false
            if let vistaOrigenLocal = self.vistaOrigenLocal {
                self.reproductorVLC?.drawable = vistaOrigenLocal
            }
        }
    }

    /**
     * Delegado invocado si iOS no logra abrir la ventana PiP para restaurar de inmediato la superficie local.
     *
     * @param pictureInPictureController Controlador AVPictureInPictureController del sistema.
     * @param error Error devuelto por AVKit.
     */
    nonisolated func pictureInPictureController(
        _ pictureInPictureController: AVPictureInPictureController,
        failedToStartPictureInPictureWithError error: Error
    ) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.estaEnModoPiP = false
            if let vistaOrigenLocal = self.vistaOrigenLocal {
                self.reproductorVLC?.drawable = vistaOrigenLocal
            }
        }
    }
}
