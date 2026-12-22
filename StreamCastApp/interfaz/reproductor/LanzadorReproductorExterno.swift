import UIKit

/// Utilidad encargada de abrir la URL del vídeo en un reproductor externo instalado (VLC, Infuse, Outplayer o selector del sistema).
@MainActor
enum LanzadorReproductorExterno {
    /**
     * Intenta abrir el stream actual en un reproductor externo instalado en iOS; si no detecta ninguno compatible,
     * abre el selector del sistema (hoja de compartir / abrir con) para la URL del vídeo.
     *
     * @param urlVideo Dirección URL del stream o archivo local de vídeo.
     * @param titulo Título del contenido para etiquetar el envío al reproductor externo.
     * @return Mensaje breve informativo para mostrar en pantalla si fue necesario usar respaldo.
     */
    @discardableResult
    static func abrir(urlVideo: String, titulo: String) -> String? {
        guard let urlOriginal = URL(string: urlVideo) else {
            return "No se encontró una URL válida para abrir externamente."
        }

        let codificada = urlVideo.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? urlVideo
        let tituloCodificado = titulo.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "Cineteca"

        let esquemasCandidatos: [String] = [
            "vlc-x-callback://x-callback-url/stream?url=\(codificada)",
            "infuse://x-callback-url/play?url=\(codificada)",
            "outplayer://\(urlVideo)",
            "nplayer-\(urlVideo)"
        ]

        for candidato in esquemasCandidatos {
            if let urlExterna = URL(string: candidato), UIApplication.shared.canOpenURL(urlExterna) {
                UIApplication.shared.open(urlExterna)
                return nil
            }
        }

        if urlOriginal.isFileURL {
            presentarHojaCompartir(elementos: [urlOriginal])
            return nil
        }

        if UIApplication.shared.canOpenURL(urlOriginal) {
            UIApplication.shared.open(urlOriginal)
            return nil
        }

        presentarHojaCompartir(elementos: [tituloCodificado, urlOriginal])
        return nil
    }

    /**
     * Presenta un UIActivityViewController sobre el controlador superior visible para enviar el enlace a otras apps.
     *
     * @param elementos Arreglo de objetos (URL o texto) a compartir con aplicaciones externas.
     */
    private static func presentarHojaCompartir(elementos: [Any]) {
        guard let escena = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene,
              let raiz = escena.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
            return
        }
        var superior = raiz
        while let presentado = superior.presentedViewController {
            superior = presentado
        }
        let actividad = UIActivityViewController(activityItems: elementos, applicationActivities: nil)
        if let popover = actividad.popoverPresentationController {
            popover.sourceView = superior.view
            popover.sourceRect = CGRect(x: superior.view.bounds.midX, y: 60, width: 1, height: 1)
        }
        superior.present(actividad, animated: true)
    }
}
