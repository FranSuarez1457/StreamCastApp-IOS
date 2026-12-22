import Foundation

/// ViewModel de la ficha de película o serie que concentra la carga TMDB, streams propios directos, episodios vistos, descargas y Supabase.
@MainActor
final class VistaModeloDetalleMedia: ObservableObject {
    let elemento: ElementoMultimedia

    @Published var tituloVisible: String
    @Published var sinopsis: String = ""
    @Published var generos: String = ""
    @Published var anio: String = ""
    @Published var textoDuracion: String = ""
    @Published var textoValoracion: String = ""
    @Published var proveedores: [String] = []
    @Published var recomendaciones: [ElementoMultimedia] = []

    @Published var titulosTemporadas: [String] = []
    @Published var temporadaSeleccionada: Int = 1
    @Published var episodios: [Episodio] = []
    @Published var episodiosVistos: Set<String> = []

    @Published var esFavorito: Bool = false
    @Published var estaVisto: Bool = false
    @Published var idImdb: String? = nil
    @Published var idTmdbResuelto: Int? = nil

    @Published var streams: [OpcionStream] = []
    @Published var streamsPropiosDisponibles: [OpcionStream] = []
    @Published var estaCargandoStreams: Bool = false
    @Published var mostrarHojaStreams: Bool = false
    @Published var mostrarHojaAgregarALista: Bool = false
    @Published var solicitarPreferenciaNotificaciones: Bool = false
    @Published var mostrarAlertaPermisoBloqueado: Bool = false
    @Published var mostrarAlertaActivarPermisoPerfil: Bool = false
    @Published var listasUsuario: [RegistroListaUsuario] = []
    @Published var avisoEstado: String? = nil

    private let supabase = ClienteSupabase.compartido
    private var descargaPendienteTrasPermiso: (() async -> Void)? = nil

    /**
     * Inicializa el ViewModel para una película o serie concreta.
     *
     * @param elemento Elemento ElementoMultimedia cuya ficha se va a presentar.
     */
    init(elemento: ElementoMultimedia) {
        self.elemento = elemento
        self.tituloVisible = elemento.titulo
    }

    /**
     * Construye la versión canónica de ElementoMultimedia con el ID TMDB resuelto y tipo normalizado para persistir en Supabase.
     *
     * @return Instancia ElementoMultimedia normalizada lista para favoritos, vistos o listas personalizadas.
     */
    var elementoCanonico: ElementoMultimedia {
        let idCanonico = idTmdbResuelto.map(String.init) ?? elemento.claveRemota
        return ElementoMultimedia(
            id: idCanonico,
            titulo: tituloVisible,
            tipo: elemento.esSerie ? "serie" : "movie",
            urlPoster: elemento.urlPoster,
            urlFondo: elemento.urlFondo ?? elemento.urlPoster,
            anio: anio.isEmpty ? elemento.anio : anio,
            valoracion: textoValoracion.isEmpty ? elemento.valoracion : textoValoracion,
            informacion: generos.isEmpty ? elemento.informacion : generos,
            sinopsis: sinopsis.isEmpty ? elemento.sinopsis : sinopsis,
            enlace: idCanonico,
            plataforma: elemento.plataforma
        )
    }

    /**
     * Indica si la película actual ya se encuentra descargada completamente en el dispositivo.
     *
     * @return true si existe un archivo local completado para esta película.
     */
    var estaDescargadaLocalmente: Bool {
        let idCanonico = idTmdbResuelto.map(String.init) ?? elemento.claveRemota
        return GestorDescargas.compartido.estaDescargado(idMedio: idCanonico) != nil
            || GestorDescargas.compartido.estaDescargado(idMedio: elemento.id) != nil
    }

    /**
     * Recarga desde SQLite el conjunto de episodios marcados como vistos por la cuenta activa.
     */
    func actualizarEpisodiosVistos() {
        var conjunto = AlmacenLocal.compartido.obtenerEpisodiosVistos()
        if let idTmdb = idTmdbResuelto ?? elemento.idTmdb {
            let claveSerie = String(idTmdb)
            let remotos = supabase.almacen.cargarEpisodiosVistosEnCache(claveSerie: claveSerie)
            for codigo in remotos {
                let partes = codigo.dropFirst().split(separator: "E")
                if partes.count == 2, let s = Int(partes[0]), let e = Int(partes[1]) {
                    conjunto.insert("\(idTmdb)_s\(s)_e\(e)")
                }
            }
            Task {
                let desdeServidor = await supabase.fuenteVistos.obtenerEpisodiosVistos(idTmdbSerie: claveSerie)
                var actualizado = AlmacenLocal.compartido.obtenerEpisodiosVistos()
                for codigo in desdeServidor {
                    let partes = codigo.dropFirst().split(separator: "E")
                    if partes.count == 2, let s = Int(partes[0]), let e = Int(partes[1]) {
                        actualizado.insert("\(idTmdb)_s\(s)_e\(e)")
                    }
                }
                self.episodiosVistos = actualizado
            }
        }
        episodiosVistos = conjunto
    }

    /**
     * Carga en paralelo metadatos TMDB, episodios (si es serie), proveedores ES, recomendaciones, IMDb ID, streams propios y favorito/visto.
     */
    func cargarTodosLosDetalles() async {
        sinopsis = elemento.sinopsis ?? ""
        generos = elemento.informacion ?? ""
        anio = elemento.anio ?? ""
        textoValoracion = elemento.valoracion ?? ""
        textoDuracion = ""
        titulosTemporadas = []
        episodios = []
        recomendaciones = []
        proveedores = []
        streamsPropiosDisponibles = []
        idImdb = nil
        avisoEstado = nil
        actualizarEpisodiosVistos()

        var idTmdbEfectivo = elemento.idTmdb
        if idTmdbEfectivo == nil && !elemento.titulo.isEmpty {
            if let resuelto = await ClienteTmdb.compartido.resolverElementoPorTitulo(titulo: elemento.titulo, esSerie: elemento.esSerie) {
                idTmdbEfectivo = resuelto.idTmdb
            }
        }
        idTmdbResuelto = idTmdbEfectivo

        if let idTmdb = idTmdbEfectivo {
            if elemento.esSerie {
                if let detalles = try? await ClienteTmdb.compartido.obtenerDetallesSerie(idTmdb: idTmdb) {
                    if !detalles.titulo.isEmpty { tituloVisible = detalles.titulo }
                    if !detalles.sinopsis.isEmpty { sinopsis = detalles.sinopsis }
                    if !detalles.generos.isEmpty { generos = detalles.generos }
                    if !detalles.anio.isEmpty { anio = detalles.anio }
                    titulosTemporadas = detalles.titulosTemporadas
                    let idSerieTexto = String(idTmdb)
                    let tempGuardada = EstadoInicio.compartido.continuarViendo
                        .first { $0.idMedio == idSerieTexto || ElementoMedia.extraerIdTmdb(desde: $0.idMedio) == idTmdb }
                        .flatMap { $0.temporada }
                    let tempInicial = (tempGuardada != nil && (1...max(1, detalles.titulosTemporadas.count)).contains(tempGuardada!))
                        ? tempGuardada!
                        : 1
                    temporadaSeleccionada = tempInicial
                    await cargarEpisodiosTemporada(tempInicial)
                }
            } else {
                if let detalles = try? await ClienteTmdb.compartido.obtenerDetallesPelicula(idTmdb: idTmdb) {
                    if !detalles.titulo.isEmpty { tituloVisible = detalles.titulo }
                    if !detalles.sinopsis.isEmpty { sinopsis = detalles.sinopsis }
                    if !detalles.generos.isEmpty { generos = detalles.generos }
                    if !detalles.anio.isEmpty { anio = detalles.anio }
                    if detalles.duracionMinutos > 0 { textoDuracion = "\(detalles.duracionMinutos) min" }
                    if !detalles.valoracion.isEmpty { textoValoracion = detalles.valoracion }
                }
            }

            async let tareaProveedores = try? ClienteTmdb.compartido.obtenerProveedoresVisualizacion(idTmdb: idTmdb, esSerie: elemento.esSerie)
            async let tareaRecomendaciones = try? ClienteTmdb.compartido.obtenerRecomendaciones(idTmdb: idTmdb, esSerie: elemento.esSerie)
            async let tareaImdb = try? ClienteTmdb.compartido.obtenerIdImdb(idTmdb: idTmdb, esSerie: elemento.esSerie)

            proveedores = (await tareaProveedores) ?? []
            recomendaciones = (await tareaRecomendaciones) ?? []
            idImdb = await tareaImdb

            if let propios = try? await supabase.obtenerStreamsPropios(
                idImdb: idImdb,
                idTmdb: idTmdb,
                tipoMedio: elemento.esSerie ? "serie" : "movie",
                temporada: elemento.esSerie ? temporadaSeleccionada : nil,
                episodio: elemento.esSerie ? 1 : nil
            ) {
                streamsPropiosDisponibles = MapeadorJsonSupabase.mapearStreamsPropios(propios)
            }
        }

        async let tareaFavoritos = try? supabase.obtenerFavoritos()
        async let tareaVistos = try? supabase.obtenerVistos()

        let canonicoActual = elementoCanonico
        esFavorito = ((await tareaFavoritos) ?? []).contains { $0.coincideCon(elemento) || $0.coincideCon(canonicoActual) }
        estaVisto = ((await tareaVistos) ?? []).contains { $0.coincideCon(elemento) || $0.coincideCon(canonicoActual) }
    }

    /**
     * Descarga desde TMDB el listado de episodios correspondiente a la temporada seleccionada.
     *
     * @param temporada Número de temporada a cargar.
     */
    func cargarEpisodiosTemporada(_ temporada: Int) async {
        guard let idTmdb = idTmdbResuelto ?? elemento.idTmdb else { return }
        episodios = (try? await ClienteTmdb.compartido.obtenerEpisodiosTemporada(idTmdb: idTmdb, numeroTemporada: temporada)) ?? []
    }

    /**
     * Carga las listas personalizadas del usuario y abre la hoja para añadir el título a una de ellas.
     */
    func abrirHojaAgregarALista() async {
        listasUsuario = (try? await supabase.obtenerListasUsuario()) ?? []
        mostrarHojaAgregarALista = true
    }

    /**
     * Añade el título actual a una lista personalizada en Supabase y sincroniza el estado del perfil.
     *
     * @param lista Registro RegistroListaUsuario de la lista destino.
     */
    func agregarALista(_ lista: RegistroListaUsuario) async {
        do {
            try await supabase.agregarMedioALista(idLista: lista.id, elemento: elementoCanonico)
            mostrarHojaAgregarALista = false
            avisoEstado = GestorIdioma.compartido.texto("anadido_a_lista_formato", lista.nombre)
            await EstadoPerfil.compartido.cargarTodo()
        } catch {
            mostrarHojaAgregarALista = false
            avisoEstado = GestorIdioma.compartido.texto("error_guardar_lista_formato", lista.nombre)
        }
    }

    /**
     * Reproduce directamente el archivo offline si existe, o el primer stream propio de Supabase sin abrir el selector;
     * si no hay ninguno disponible, abre HojaSelectorFuentes para buscar en addons Stremio.
     *
     * @param enrutador Enrutador EnrutadorApp para lanzar PantallaReproductor.
     */
    func cargarFuentesOReproducirOffline(enrutador: EnrutadorApp) async {
        let idCanonico = idTmdbResuelto.map(String.init) ?? elemento.claveRemota
        let descargaLocal = GestorDescargas.compartido.estaDescargado(idMedio: idCanonico)
            ?? GestorDescargas.compartido.estaDescargado(idMedio: elemento.id)

        if let descargaLocal,
           let urlLocal = GestorDescargas.compartido.urlArchivoLocal(para: descargaLocal) {
            let posicionGuardada = await RepositorioMultimedia.compartido.obtenerPosicionGuardadaMs(idMedio: idCanonico)
            enrutador.abrirReproductor(
                DatosReproduccion(
                    urlVideo: urlLocal.absoluteString,
                    titulo: tituloVisible,
                    urlsAlternativas: [],
                    urlPoster: elemento.urlPoster,
                    idMedio: idCanonico,
                    tipoMedio: elemento.esSerie ? "serie" : "movie",
                    posicionInicialMs: posicionGuardada,
                    idImdbSerie: idImdb,
                    idTmdbSerie: idTmdbResuelto ?? elemento.idTmdb,
                    numeroTemporada: nil,
                    numeroEpisodio: nil,
                    tituloSerie: nil
                )
            )
            return
        }

        if let primerPropio = streamsPropiosDisponibles.first {
            streams = streamsPropiosDisponibles
            await reproducirOpcionStream(primerPropio, enrutador: enrutador)
            return
        }

        await abrirSelectorFuentes()
    }

    /**
     * Abre manualmente la hoja selectora de fuentes y consulta todos los proveedores disponibles (propios + Stremio).
     */
    func abrirSelectorFuentes() async {
        mostrarHojaStreams = true
        estaCargandoStreams = true
        streams = await ResolutorStreams.compartido.obtenerFuentes(
            idImdb: idImdb,
            idTmdb: idTmdbResuelto ?? elemento.idTmdb,
            esSerie: elemento.esSerie,
            temporada: temporadaSeleccionada,
            episodio: 1,
            claveRealDebrid: supabase.claveRealDebrid
        )
        estaCargandoStreams = false
    }

    /**
     * Comprueba el permiso real de almacenamiento multimedia en iOS (PHPhotoLibrary).
     * Si no está determinado, lanza directamente el popup nativo de iOS; si está bloqueado en Ajustes o desactivado en Perfil, presenta la alerta adecuada.
     *
     * @param accionPendiente Acción de descarga a reanudar tras activar la preferencia desde Perfil.
     * @return true si el permiso está concedido y se puede continuar con la descarga; false en caso contrario.
     */
    private func asegurarPermisoAlmacenamiento(para accionPendiente: @escaping () async -> Void) async -> Bool {
        let resultado = await GestorPermisoAlmacenamiento.compartido.verificarParaAccion()
        switch resultado {
        case .concedido:
            return true
        case .denegadoEnPopup:
            avisoEstado = GestorIdioma.compartido.texto("Sin permiso de almacenamiento no se pueden descargar contenidos.")
            return false
        case .bloqueadoEnSistema, .desactivadoEnPerfil:
            descargaPendienteTrasPermiso = accionPendiente
            if mostrarHojaStreams {
                mostrarHojaStreams = false
                try? await Task.sleep(nanoseconds: 350_000_000)
            }
            if resultado == .bloqueadoEnSistema {
                mostrarAlertaPermisoBloqueado = true
            } else {
                mostrarAlertaActivarPermisoPerfil = true
            }
            return false
        }
    }

    /**
     * Inicia la descarga directa de una película verificando primero el permiso real de almacenamiento en iOS.
     */
    func descargarPeliculaDirectamente() async {
        guard await asegurarPermisoAlmacenamiento(para: { [weak self] in
            await self?.descargarPeliculaDirectamente()
        }) else {
            return
        }
        if let propio = streamsPropiosDisponibles.first(where: { $0.urlVideo.hasPrefix("http") }) {
            await descargarOpcionStream(propio)
        } else {
            await abrirSelectorFuentes()
        }
    }

    /**
     * Reactiva la preferencia de almacenamiento (ya autorizado en iOS) y reanuda la descarga pendiente si existe.
     */
    func confirmarPermisoAlmacenamientoYReanudar() async {
        await GestorPermisoAlmacenamiento.compartido.establecerPreferencia(true)
        let pendiente = descargaPendienteTrasPermiso
        descargaPendienteTrasPermiso = nil
        if GestorPermisoAlmacenamiento.compartido.estaConcedido {
            await pendiente?()
        } else {
            avisoEstado = GestorIdioma.compartido.texto("Sin permiso de almacenamiento no se pueden descargar contenidos.")
        }
    }

    /**
     * Cancela cualquier descarga pendiente e informa al usuario del bloqueo sin permiso de almacenamiento.
     */
    func rechazarPermisoAlmacenamiento() {
        descargaPendienteTrasPermiso = nil
        avisoEstado = GestorIdioma.compartido.texto("Sin permiso de almacenamiento no se pueden descargar contenidos.")
    }

    /**
     * Resuelve la fuente elegida (vía Real-Debrid si es magnet), recupera la posición guardada y lanza PantallaReproductor.
     *
     * @param opcion Opción OpcionStream seleccionada por el usuario.
     * @param enrutador Enrutador EnrutadorApp para abrir el reproductor.
     */
    func reproducirOpcionStream(_ opcion: OpcionStream, enrutador: EnrutadorApp) async {
        var urlFinal = opcion.urlVideo
        if urlFinal.hasPrefix("magnet:") && !opcion.hashInfo.isEmpty {
            do {
                urlFinal = try await ResolutorStreams.compartido.resolverTorrentViaRealDebrid(
                    hashInfo: opcion.hashInfo,
                    claveApi: supabase.claveRealDebrid ?? ""
                )
            } catch {
                avisoEstado = error.localizedDescription
                return
            }
        }

        let idCanonico = idTmdbResuelto.map(String.init) ?? elemento.claveRemota
        let alternativas = streams.filter { $0.urlVideo.hasPrefix("http") && $0.urlVideo != urlFinal }.prefix(4).map(\.urlVideo)
        let posicionGuardada = await RepositorioMultimedia.compartido.obtenerPosicionGuardadaMs(
            idMedio: idCanonico,
            temporada: elemento.esSerie ? temporadaSeleccionada : nil,
            episodio: elemento.esSerie ? 1 : nil
        )

        enrutador.abrirReproductor(
            DatosReproduccion(
                urlVideo: urlFinal,
                titulo: tituloVisible,
                urlsAlternativas: Array(alternativas),
                urlPoster: elemento.urlPoster,
                idMedio: idCanonico,
                tipoMedio: elemento.esSerie ? "serie" : "movie",
                posicionInicialMs: posicionGuardada,
                idImdbSerie: idImdb,
                idTmdbSerie: idTmdbResuelto ?? elemento.idTmdb,
                numeroTemporada: elemento.esSerie ? temporadaSeleccionada : nil,
                numeroEpisodio: elemento.esSerie ? 1 : nil,
                tituloSerie: elemento.esSerie ? tituloVisible : nil
            )
        )
    }

    /**
     * Resuelve la URL directa de descarga (usando Real-Debrid si es magnet) e inicia la descarga offline.
     *
     * @param opcion Fuente OpcionStream seleccionada para descargar.
     */
    func descargarOpcionStream(_ opcion: OpcionStream) async {
        guard await asegurarPermisoAlmacenamiento(para: { [weak self] in
            await self?.descargarOpcionStream(opcion)
        }) else {
            return
        }
        var urlFinal = opcion.urlVideo
        if urlFinal.hasPrefix("magnet:") {
            guard !opcion.hashInfo.isEmpty else {
                avisoEstado = GestorIdioma.compartido.texto("Esta fuente magnet no puede descargarse directamente.")
                return
            }
            avisoEstado = GestorIdioma.compartido.texto("Resolviendo descarga en Real-Debrid...")
            do {
                urlFinal = try await ResolutorStreams.compartido.resolverTorrentViaRealDebrid(
                    hashInfo: opcion.hashInfo,
                    claveApi: supabase.claveRealDebrid ?? ""
                )
            } catch {
                avisoEstado = error.localizedDescription
                return
            }
        }

        guard urlFinal.lowercased().hasPrefix("http") else {
            avisoEstado = GestorIdioma.compartido.texto("La URL de esta fuente no es descargable.")
            return
        }

        let idCanonico = idTmdbResuelto.map(String.init) ?? elemento.claveRemota
        let resultado = GestorDescargas.compartido.iniciarDescarga(
            idMedio: idCanonico,
            titulo: tituloVisible,
            subtexto: "\(opcion.calidad) • \(opcion.etiquetaIdioma)",
            urlPoster: elemento.urlPoster,
            urlVideo: urlFinal,
            tipo: "MOVIE"
        )
        switch resultado {
        case .success:
            avisoEstado = GestorIdioma.compartido.texto("Descarga iniciada.")
            if mostrarHojaStreams {
                mostrarHojaStreams = false
                try? await Task.sleep(nanoseconds: 350_000_000)
            }
            if !GestorNotificacionesDescargas.compartido.dialogoPreferenciaMostrado {
                solicitarPreferenciaNotificaciones = true
            }
        case .failure(let error):
            avisoEstado = error.localizedDescription
        }
    }

    /**
     * Alterna el estado de favorito del título actual y sincroniza el cambio en Supabase y EstadoPerfil.
     */
    func alternarFavorito() async {
        let estadoObjetivo = !esFavorito
        let elementoObjetivo = elementoCanonico
        esFavorito = estadoObjetivo
        do {
            if estadoObjetivo {
                try await supabase.agregarFavorito(elementoObjetivo)
                if !EstadoPerfil.compartido.listaGuardados.contains(where: { $0.coincideCon(elementoObjetivo) }) {
                    EstadoPerfil.compartido.listaGuardados.insert(elementoObjetivo, at: 0)
                }
                avisoEstado = GestorIdioma.compartido.texto("Añadido a Mi Lista")
            } else {
                try await supabase.eliminarFavorito(idMedio: elemento.claveRemota, titulo: elemento.titulo)
                if elementoObjetivo.claveRemota != elemento.claveRemota {
                    try? await supabase.eliminarFavorito(idMedio: elementoObjetivo.claveRemota, titulo: elemento.titulo)
                }
                EstadoPerfil.compartido.listaGuardados.removeAll { $0.coincideCon(elemento) || $0.coincideCon(elementoObjetivo) }
                avisoEstado = GestorIdioma.compartido.texto("Eliminado de Mi Lista")
            }
        } catch {
            esFavorito = !estadoObjetivo
            avisoEstado = GestorIdioma.compartido.texto("No se pudo sincronizar con Supabase.")
        }
    }

    /**
     * Alterna el estado de visto del título actual sincronizándolo en local, Supabase, EstadoPerfil y EstadoInicio.
     */
    func alternarVisto() async {
        let estadoObjetivo = !estaVisto
        let elementoObjetivo = elementoCanonico
        estaVisto = estadoObjetivo
        do {
            if estadoObjetivo {
                try await RepositorioMultimedia.compartido.marcarComoVisto(elemento: elementoObjetivo)
                if !EstadoPerfil.compartido.listaVistos.contains(where: { $0.coincideCon(elementoObjetivo) }) {
                    EstadoPerfil.compartido.listaVistos.insert(elementoObjetivo, at: 0)
                }
                await EstadoInicio.compartido.actualizarContinuarViendo()
                avisoEstado = GestorIdioma.compartido.texto("Marcado como visto")
            } else {
                try await supabase.eliminarVisto(idMedio: elemento.claveRemota, titulo: elemento.titulo)
                if elementoObjetivo.claveRemota != elemento.claveRemota {
                    try? await supabase.eliminarVisto(idMedio: elementoObjetivo.claveRemota, titulo: elemento.titulo)
                }
                EstadoPerfil.compartido.listaVistos.removeAll { $0.coincideCon(elemento) || $0.coincideCon(elementoObjetivo) }
                avisoEstado = GestorIdioma.compartido.texto("Quitado de vistos")
            }
        } catch {
            estaVisto = !estadoObjetivo
            avisoEstado = GestorIdioma.compartido.texto("No se pudo sincronizar con Supabase.")
        }
    }
}
