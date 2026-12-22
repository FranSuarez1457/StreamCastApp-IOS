import SwiftUI
import UIKit

/// Caché compartida en memoria para evitar cancelaciones (-999) y redescargas constantes en carruseles como BannerPrincipalTendencias.
final class CacheImagenesBanner {
    static let compartido = CacheImagenesBanner()
    private let cache = NSCache<NSString, UIImage>()

    /**
     * Inicializador privado que configura el límite de memoria de la caché de imágenes del banner.
     */
    private init() {
        cache.countLimit = 40
    }

    /**
     * Recupera una imagen ya descargada desde la caché en memoria para una URL concreta.
     *
     * @param cadenaUrl Dirección URL de la imagen.
     * @return Instancia UIImage cacheada o nil si aún no se ha descargado.
     */
    func imagen(para cadenaUrl: String) -> UIImage? {
        cache.object(forKey: cadenaUrl as NSString)
    }

    /**
     * Almacena en caché una imagen descargada asociada a su URL de origen.
     *
     * @param imagen Imagen UIImage decodificada.
     * @param cadenaUrl Dirección URL clave de la imagen.
     */
    func guardar(_ imagen: UIImage, para cadenaUrl: String) {
        cache.setObject(imagen, forKey: cadenaUrl as NSString)
    }
}

/// Vista de imagen asíncrona respaldada por CacheImagenesBanner para evitar parpadeos y cancelaciones en carruseles.
struct ImagenBannerCacheada: View {
    let cadenaUrl: String?
    @State private var imagenCargada: UIImage? = nil

    var body: some View {
        Group {
            if let imagenUI = imagenCargada {
                Image(uiImage: imagenUI)
                    .resizable()
                    .scaledToFill()
            } else {
                Rectangle().fill(Color.tarjetaOscura)
            }
        }
        .task(id: cadenaUrl) {
            await cargarSiEsNecesario()
        }
    }

    /**
     * Carga la imagen del banner desde la caché en memoria o la descarga una sola vez desde la red.
     */
    private func cargarSiEsNecesario() async {
        guard let cadenaUrl, !cadenaUrl.isEmpty else { return }
        if let cacheada = CacheImagenesBanner.compartido.imagen(para: cadenaUrl) {
            imagenCargada = cacheada
            return
        }
        guard let url = URL(string: cadenaUrl) else { return }
        do {
            let (datos, respuesta) = try await URLSession.shared.data(from: url)
            guard let http = respuesta as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode),
                  let imagen = UIImage(data: datos) else { return }
            CacheImagenesBanner.compartido.guardar(imagen, para: cadenaUrl)
            imagenCargada = imagen
        } catch {
            // Ignorar cancelación normal si la vista sale de pantalla
        }
    }
}
