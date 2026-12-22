import Foundation
import Photos

/// Gestor del permiso nativo de almacenamiento multimedia en iOS (PHPhotoLibrary).
/// Reutiliza el ciclo de vida común de permisos de `GestorPermisoBase`.
@MainActor
final class GestorPermisoAlmacenamiento: GestorPermisoBase {
    static let compartido = GestorPermisoAlmacenamiento()

    private init() {
        super.init(
            clavePreferenciaActiva: "streamcast_permiso_almacenamiento_activo",
            claveDialogoMostrado: "streamcast_dialogo_almacenamiento_mostrado"
        )
    }

    override func consultarEstadoSistema() async -> EstadoPermisoSistema {
        Self.mapearEstado(PHPhotoLibrary.authorizationStatus(for: .addOnly))
    }

    override func solicitarAutorizacionSistema() async -> EstadoPermisoSistema {
        let actual = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if actual == .notDetermined {
            let nuevo = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
            return Self.mapearEstado(nuevo)
        }
        return Self.mapearEstado(actual)
    }

    /**
     * Exporta un archivo de vídeo descargado a la biblioteca de Fotos de iOS usando el permiso concedido.
     *
     * @param urlArchivo URL local del vídeo descargado.
     * @throws Error si no hay permiso concedido o si Photos rechaza el archivo.
     */
    func exportarVideoAFotos(urlArchivo: URL) async throws {
        guard estaConcedido else {
            throw NSError(
                domain: "GestorPermisoAlmacenamiento",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: GestorIdioma.compartido.texto("Sin permiso de almacenamiento no se pueden descargar contenidos.")]
            )
        }
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: urlArchivo)
        }
    }

    private static func mapearEstado(_ estado: PHAuthorizationStatus) -> EstadoPermisoSistema {
        switch estado {
        case .notDetermined:
            return .noDeterminado
        case .authorized, .limited:
            return .autorizado
        case .denied, .restricted:
            return .denegado
        @unknown default:
            return .denegado
        }
    }
}
