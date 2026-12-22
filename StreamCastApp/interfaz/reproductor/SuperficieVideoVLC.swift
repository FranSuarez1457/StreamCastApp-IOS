import SwiftUI
import UIKit
import VLCKitSPM

/// Vista puente de UIKit que ofrece la superficie nativa negra donde VLCMediaPlayer renderiza el vídeo.
struct SuperficieVideoVLC: UIViewRepresentable {
    let reproductor: VLCMediaPlayer
    var enModoPiP: Bool = false
    var alCrearSuperficie: ((UIView) -> Void)? = nil

    /**
     * Crea la vista UIView negra nativa de UIKit y la asigna como superficie drawable de VLCMediaPlayer.
     *
     * @param context Contexto de representación UIViewRepresentable de SwiftUI.
     * @return UIView donde VLC renderiza los fotogramas del vídeo.
     */
    func makeUIView(context: Context) -> UIView {
        let vista = UIView()
        vista.backgroundColor = .black
        reproductor.drawable = vista
        DispatchQueue.main.async {
            alCrearSuperficie?(vista)
        }
        return vista
    }

    /**
     * Garantiza que VLCMediaPlayer mantenga vinculada la vista UIView activa cuando no está renderizando dentro de PiP.
     *
     * @param uiView Superficie UIView existente.
     * @param context Contexto de representación UIViewRepresentable.
     */
    func updateUIView(_ uiView: UIView, context: Context) {
        if !enModoPiP, (reproductor.drawable as? UIView) !== uiView {
            reproductor.drawable = uiView
        }
    }
}
