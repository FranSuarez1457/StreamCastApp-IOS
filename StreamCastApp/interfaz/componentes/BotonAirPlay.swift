import SwiftUI
import AVKit

/// Componente puente de UIKit que expone el selector nativo de rutas AirPlay (AVRoutePickerView) en SwiftUI.
struct BotonAirPlay: UIViewRepresentable {
    var colorTinte: UIColor = .white
    var colorTinteActivo: UIColor = UIColor(red: 1.0, green: 0.55, blue: 0.0, alpha: 1.0)

    /**
     * Crea y configura el selector nativo AVRoutePickerView de UIKit priorizando dispositivos de vídeo AirPlay.
     *
     * @param context Contexto de representación UIViewRepresentable proporcionado por SwiftUI.
     * @return Instancia configurada de AVRoutePickerView.
     */
    func makeUIView(context: Context) -> AVRoutePickerView {
        let selector = AVRoutePickerView()
        selector.tintColor = colorTinte
        selector.activeTintColor = colorTinteActivo
        selector.prioritizesVideoDevices = true
        return selector
    }

    /**
     * Actualiza los colores de tinte del selector AirPlay cuando cambian las propiedades de la vista SwiftUI.
     *
     * @param uiView Instancia existente de AVRoutePickerView.
     * @param context Contexto de representación UIViewRepresentable.
     */
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
        uiView.tintColor = colorTinte
        uiView.activeTintColor = colorTinteActivo
    }
}
