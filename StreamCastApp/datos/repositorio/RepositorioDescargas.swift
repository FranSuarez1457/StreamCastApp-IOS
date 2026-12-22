import Foundation

/// Alias de compatibilidad hacia RepositorioDescargas.
typealias GestorDescargas = RepositorioDescargas

/// Gestor singleton de descargas offline con URLSession en segundo plano, pool concurrente de 2 tareas, SQLite y notificaciones.
@MainActor
final class RepositorioDescargas: NSObject, ObservableObject {
    static let compartido = RepositorioDescargas()

    static let identificadorSesionFondo = "com.streamcastapp.descargas.bg"
    private let maximoDescargasSimultaneas = 2
    private let claveAutoEliminar = "streamcast_descarga_inteligente_autoeliminar"

    @Published private(set) var descargas: [ElementoDescarga] = []
    @Published var autoEliminarAlCompletar: Bool {
        didSet {
            UserDefaults.standard.set(autoEliminarAlCompletar, forKey: claveAutoEliminar)
        }
    }

    private let almacen = FuenteDatosLocalDescargas.compartido
    private let gestorArchivos = FileManager.default
    private var tareasActivas: [Int64: URLSessionDownloadTask] = [:]
    private var colaPendientes: [(idDescarga: Int64, url: URL)] = []
    private var manejadorEventosFondo: (() -> Void)? = nil

    private lazy var sesionUrl: URLSession = {
        let configuracion = URLSessionConfiguration.background(withIdentifier: Self.identificadorSesionFondo)
        configuracion.isDiscretionary = false
        configuracion.sessionSendsLaunchEvents = true
        configuracion.allowsCellularAccess = true
        configuracion.httpMaximumConnectionsPerHost = maximoDescargasSimultaneas
        return URLSession(configuration: configuracion, delegate: self, delegateQueue: nil)
    }()

    /**
     * Obtiene (y crea si no existe) el directorio local `StreamCastDownloads` dentro de Documents para guardar descargas.
     *
     * @return URL local del directorio de descargas de la aplicación.
     */
    private var directorioDescargas: URL {
        let documentos = gestorArchivos.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let directorio = documentos.appendingPathComponent("StreamCastDownloads", isDirectory: true)
        if !gestorArchivos.fileExists(atPath: directorio.path) {
            try? gestorArchivos.createDirectory(at: directorio, withIntermediateDirectories: true)
        }
        return directorio
    }

    /**
     * Inicializa el gestor singleton de descargas, restaura la preferencia de descarga inteligente y sincroniza SQLite con disco.
     */
    private override init() {
        let tienePref = UserDefaults.standard.object(forKey: claveAutoEliminar) != nil
        self.autoEliminarAlCompletar = tienePref ? UserDefaults.standard.bool(forKey: claveAutoEliminar) : true
        super.init()
        actualizarDescargas()
        _ = sesionUrl
    }

    /**
     * Registra el bloque de finalización entregado por iOS cuando concluyen eventos de una URLSession en segundo plano.
     *
     * @param identificador Identificador de la sesión en segundo plano despertada por iOS.
     * @param manejador Bloque completionHandler de UIApplicationDelegate.
     */
    func registrarManejadorEventosFondo(identificador: String, manejador: @escaping () -> Void) {
        if identificador == Self.identificadorSesionFondo {
            manejadorEventosFondo = manejador
            _ = sesionUrl
        } else {
            manejador()
        }
    }

    /**
     * Recarga el listado de descargas desde SQLite y elimina registros completados cuyo archivo físico ya no exista en disco.
     */
    func actualizarDescargas() {
        var cargadas = almacen.cargarDescargas()
        cargadas.removeAll { elemento in
            if elemento.estado == .completada, let nombre = elemento.nombreArchivoLocal {
                let ruta = directorioDescargas.appendingPathComponent(nombre).path
                return !gestorArchivos.fileExists(atPath: ruta)
            }
            return false
        }
        almacen.guardarDescargas(cargadas)
        self.descargas = cargadas.sorted { $0.creadoEn > $1.creadoEn }
    }

    /**
     * Consulta los bytes libres disponibles en el dispositivo solo si el usuario concedió permiso de almacenamiento.
     *
     * @return Espacio libre en bytes si el permiso está concedido; nil si el permiso no ha sido otorgado.
     */
    func bytesDisponiblesAlmacenamiento() -> Int64? {
        guard GestorPermisoAlmacenamiento.compartido.estaConcedido else {
            return nil
        }
        let atributos = try? gestorArchivos.attributesOfFileSystem(forPath: NSHomeDirectory())
        return (atributos?[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
    }

    /**
     * Obtiene la URL local de un archivo descargado si su estado es completado y existe físicamente en disco.
     *
     * @param elemento Elemento ElementoDescarga del cual se desea obtener la ruta local.
     * @return URL del archivo local si existe y está completado; nil en caso contrario.
     */
    func urlArchivoLocal(para elemento: ElementoDescarga) -> URL? {
        guard elemento.estado == .completada, let nombreArchivo = elemento.nombreArchivoLocal else { return nil }
        let url = directorioDescargas.appendingPathComponent(nombreArchivo)
        return gestorArchivos.fileExists(atPath: url.path) ? url : nil
    }

    /**
     * Comprueba si un título ya se encuentra descargado y listo para reproducirse sin conexión.
     *
     * @param idMedio Identificador del contenido multimedia.
     * @return Instancia ElementoDescarga completada y verificada en disco, o nil si no está descargada.
     */
    func estaDescargado(idMedio: String) -> ElementoDescarga? {
        descargas.first { $0.idMedio == idMedio && $0.estado == .completada && urlArchivoLocal(para: $0) != nil }
    }

    /**
     * Elimina automáticamente un archivo descargado cuando el usuario completa su visualización si la Descarga Inteligente está activa.
     *
     * @param idMedio Identificador del título o episodio cuya reproducción ha finalizado (>= 92%).
     */
    func eliminarSiDescargaInteligente(idMedio: String) {
        guard autoEliminarAlCompletar, let descargado = estaDescargado(idMedio: idMedio) else { return }
        eliminarDescarga(descargado)
    }

    /**
     * Valida límites de cuota y espacio libre, persiste en SQLite e inicia o encola una descarga HTTP en segundo plano (máximo 2 simultáneas).
     *
     * @param idMedio Identificador del título multimedia.
     * @param titulo Título visible de la descarga.
     * @param subtexto Texto secundario (calidad e idioma).
     * @param urlPoster URL del póster para mostrar en la vista de descargas.
     * @param urlVideo URL HTTP/HTTPS directa del archivo de vídeo a descargar.
     * @param tipo Tipo de medio ("MOVIE" o "SERIE").
     * @return Result indicando éxito al encolar la descarga o un Error descriptivo si falló la validación.
     */
    func iniciarDescarga(
        idMedio: String,
        titulo: String,
        subtexto: String?,
        urlPoster: String?,
        urlVideo: String,
        tipo: String = "MOVIE"
    ) -> Result<Void, Error> {
        guard GestorPermisoAlmacenamiento.compartido.estaConcedido else {
            return .failure(NSError(domain: "GestorDescargas", code: 4, userInfo: [NSLocalizedDescriptionKey: GestorIdioma.compartido.texto("Sin permiso de almacenamiento no se pueden descargar contenidos.")]))
        }
        if descargas.count >= Constantes.maximoDescargasActivas {
            return .failure(NSError(domain: "GestorDescargas", code: 1, userInfo: [NSLocalizedDescriptionKey: GestorIdioma.compartido.texto("limite_descargas_formato", Int64(Constantes.maximoDescargasActivas))]))
        }
        if (bytesDisponiblesAlmacenamiento() ?? 0) < Constantes.bytesLibresMinimosRequeridos {
            return .failure(NSError(domain: "GestorDescargas", code: 2, userInfo: [NSLocalizedDescriptionKey: GestorIdioma.compartido.texto("Espacio insuficiente en el dispositivo (mínimo 1.5 GB).")]))
        }
        guard let url = URL(string: urlVideo) else {
            return .failure(NSError(domain: "GestorDescargas", code: 3, userInfo: [NSLocalizedDescriptionKey: GestorIdioma.compartido.texto("URL de descarga inválida.")]))
        }

        let idDescarga = Int64(Date().timeIntervalSince1970 * 1000)
        let extensionArchivo = url.pathExtension.isEmpty ? "mp4" : url.pathExtension
        let nombreArchivo = "media_\(idMedio)_\(idDescarga).\(extensionArchivo)"

        let estadoInicial: EstadoDescarga = tareasActivas.count < maximoDescargasSimultaneas ? .descargando : .pausada
        let elemento = ElementoDescarga(
            idDescarga: idDescarga,
            idMedio: idMedio,
            titulo: titulo,
            subtexto: subtexto,
            urlPoster: urlPoster,
            urlVideo: urlVideo,
            nombreArchivoLocal: nombreArchivo,
            estado: estadoInicial,
            tipo: tipo
        )

        descargas.insert(elemento, at: 0)
        almacen.guardarDescargas(descargas)

        colaPendientes.append((idDescarga: idDescarga, url: url))
        procesarColaDescargas()
        return .success(())
    }

    /**
     * Arranca las siguientes descargas de la cola respetando el límite concurrente de 2 descargas simultáneas.
     */
    private func procesarColaDescargas() {
        while tareasActivas.count < maximoDescargasSimultaneas, !colaPendientes.isEmpty {
            let siguiente = colaPendientes.removeFirst()
            if let indice = descargas.firstIndex(where: { $0.idDescarga == siguiente.idDescarga }) {
                descargas[indice].estado = .descargando
                almacen.guardarDescargas(descargas)
            }
            let tarea = sesionUrl.downloadTask(with: siguiente.url)
            tarea.taskDescription = "\(siguiente.idDescarga)"
            tareasActivas[siguiente.idDescarga] = tarea
            tarea.resume()
        }
    }

    /**
     * Cancela una descarga activa o encolada, borra el archivo local del disco y elimina su registro de SQLite.
     *
     * @param elemento Elemento ElementoDescarga a eliminar.
     */
    func eliminarDescarga(_ elemento: ElementoDescarga) {
        colaPendientes.removeAll { $0.idDescarga == elemento.idDescarga }
        if let tarea = tareasActivas.removeValue(forKey: elemento.idDescarga) {
            tarea.cancel()
        }
        if let nombreArchivo = elemento.nombreArchivoLocal {
            let url = directorioDescargas.appendingPathComponent(nombreArchivo)
            try? gestorArchivos.removeItem(at: url)
        }
        descargas.removeAll { $0.idDescarga == elemento.idDescarga }
        almacen.guardarDescargas(descargas)
        procesarColaDescargas()
    }

    /**
     * Formatea una cantidad de bytes en una cadena legible para el usuario (MB, GB, etc.).
     *
     * @param bytes Número de bytes a formatear.
     * @return Cadena formateada según estilo de archivo del sistema (por ejemplo, "4,52 GB").
     */
    static func formatearBytes(_ bytes: Int64) -> String {
        GestorIdioma.compartido.formatearBytes(bytes)
    }
}

extension RepositorioDescargas: URLSessionDownloadDelegate {
    /**
     * Delegado de URLSession invocado periódicamente al recibir datos para actualizar el progreso de descarga.
     *
     * @param session Instancia de URLSession que gestiona la transferencia.
     * @param downloadTask Tarea de descarga en curso.
     * @param bytesWritten Bytes escritos en el último paquete recibido.
     * @param totalBytesWritten Total acumulado de bytes descargados hasta el momento.
     * @param totalBytesExpectedToWrite Tamaño total esperado del archivo en bytes.
     */
    nonisolated func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard let textoId = downloadTask.taskDescription, let idDescarga = Int64(textoId) else { return }
        Task { @MainActor in
            guard let indice = self.descargas.firstIndex(where: { $0.idDescarga == idDescarga }) else { return }
            self.descargas[indice].bytesDescargados = totalBytesWritten
            if totalBytesExpectedToWrite > 0 {
                self.descargas[indice].bytesTotales = totalBytesExpectedToWrite
            }
        }
    }

    /**
     * Delegado de URLSession invocado al completarse la descarga para mover el archivo al directorio definitivo y notificar.
     *
     * @param session Instancia de URLSession que completó la descarga.
     * @param downloadTask Tarea de descarga finalizada.
     * @param location Ruta temporal donde el sistema guardó el archivo descargado.
     */
    nonisolated func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        guard let textoId = downloadTask.taskDescription, let idDescarga = Int64(textoId) else { return }
        let copiaTemporal = FileManager.default.temporaryDirectory.appendingPathComponent("dl_\(idDescarga)")
        try? FileManager.default.removeItem(at: copiaTemporal)
        try? FileManager.default.moveItem(at: location, to: copiaTemporal)

        Task { @MainActor in
            guard let indice = self.descargas.firstIndex(where: { $0.idDescarga == idDescarga }),
                  let nombreArchivo = self.descargas[indice].nombreArchivoLocal else { return }
            let titulo = self.descargas[indice].titulo
            let destino = self.directorioDescargas.appendingPathComponent(nombreArchivo)
            try? FileManager.default.removeItem(at: destino)
            do {
                try FileManager.default.moveItem(at: copiaTemporal, to: destino)
                self.descargas[indice].estado = .completada
                GestorNotificacionesDescargas.compartido.notificarDescargaCompletada(titulo: titulo)
            } catch {
                self.descargas[indice].estado = .fallida
                GestorNotificacionesDescargas.compartido.notificarDescargaFallida(titulo: titulo)
            }
            self.tareasActivas.removeValue(forKey: idDescarga)
            self.almacen.guardarDescargas(self.descargas)
            self.procesarColaDescargas()
        }
    }

    /**
     * Delegado de URLSession invocado al terminar la tarea con error para marcar la descarga como fallida y avanzar la cola.
     *
     * @param session Instancia de URLSession asociada.
     * @param task Tarea finalizada.
     * @param error Error ocurrido durante la descarga, o nil si finalizó sin errores.
     */
    nonisolated func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error, let textoId = task.taskDescription, let idDescarga = Int64(textoId) else { return }
        if (error as NSError).code == NSURLErrorCancelled { return }
        Task { @MainActor in
            if let indice = self.descargas.firstIndex(where: { $0.idDescarga == idDescarga }) {
                let titulo = self.descargas[indice].titulo
                self.descargas[indice].estado = .fallida
                self.almacen.guardarDescargas(self.descargas)
                GestorNotificacionesDescargas.compartido.notificarDescargaFallida(titulo: titulo)
            }
            self.tareasActivas.removeValue(forKey: idDescarga)
            self.procesarColaDescargas()
        }
    }

    /**
     * Delegado invocado por iOS cuando se terminaron de entregar todos los eventos de la sesión en segundo plano.
     *
     * @param session Instancia URLSession cuyos eventos en segundo plano han finalizado.
     */
    nonisolated func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        Task { @MainActor in
            let manejador = self.manejadorEventosFondo
            self.manejadorEventosFondo = nil
            manejador?()
        }
    }
}
