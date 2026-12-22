import SwiftUI

/// Pantalla de detalle de un episodio individual con reproducción directa (streams propios/offline), descarga, selector de fuentes y marca de visto.
struct PantallaDetalleEpisodio: View {
    let nombreSerie: String
    let idTmdbSerie: String
    let urlPoster: String?
    let episodio: Episodio

    @EnvironmentObject var enrutador: EnrutadorApp
    @EnvironmentObject var supabase: ClienteSupabase
    @ObservedObject private var gestorIdioma = GestorIdioma.compartido

    @State private var idImdb: String? = nil
    @State private var streams: [OpcionStream] = []
    @State private var streamsPropios: [OpcionStream] = []
    @State private var estaCargandoStreams = false
    @State private var mostrarHojaStreams = false
    @State private var estaVisto = false
    @State private var avisoEstado: String? = nil
    @State private var mostrarDialogoNotificaciones = false
    @State private var mostrarAlertaPermisoBloqueado = false
    @State private var mostrarAlertaActivarPermisoPerfil = false
    @State private var opcionPendienteDescarga: OpcionStream? = nil
    @State private var reanudarDescargaDirectaTrasPermiso = false

    /**
     * Identificador canónico único del episodio usado para descargas offline y seguimiento de vistos por cuenta.
     *
     * @return Cadena en formato "<idTmdbSerie>_s<temporada>_e<episodio>".
     */
    private var idCanonicoEpisodio: String {
        "\(idTmdbSerie)_s\(episodio.numeroTemporada)_e\(episodio.numeroEpisodio)"
    }

    /**
     * Devuelve el prefijo localizado de temporada ("S" en inglés o "T" en español).
     *
     * @return Letra de prefijo para etiquetas de temporada/episodio.
     */
    private var prefijoTemporada: String {
        gestorIdioma.codigoEfectivo == "en" ? "S" : "T"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GeometryReader { geometria in
                    AsyncImage(url: URL(string: episodio.urlImagen ?? urlPoster ?? "")) { fase in
                        switch fase {
                        case .success(let imagen): imagen.resizable().scaledToFill()
                        default: Rectangle().fill(Color.tarjetaOscura)
                        }
                    }
                    .frame(width: geometria.size.width, height: 220)
                    .clipped()
                }
                .frame(height: 220)

                VStack(alignment: .leading, spacing: 10) {
                    Text(nombreSerie)
                        .font(.caption.bold())
                        .foregroundStyle(Color.acentoPrincipalResplandor)
                    Text("\(prefijoTemporada)\(episodio.numeroTemporada) • E\(episodio.numeroEpisodio): \(episodio.titulo)")
                        .font(.title3.bold())
                        .foregroundStyle(Color.textoPrincipal)

                    if let duracion = episodio.duracion {
                        Text(duracion)
                            .font(.caption)
                            .foregroundStyle(Color.textoSecundario)
                    }

                    // Barra de acciones: Reproducir, Descargar y Marcar episodio como visto
                    HStack(spacing: 10) {
                        Button {
                            Task { await reproducirORecargarFuentes() }
                        } label: {
                            Label("Reproducir episodio", systemImage: "play.fill")
                                .font(.subheadline.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color.acentoPrincipalBrillante)
                                .foregroundStyle(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }

                        Button {
                            Task { await descargarEpisodioDirectamente() }
                        } label: {
                            Image(systemName: GestorDescargas.compartido.estaDescargado(idMedio: idCanonicoEpisodio) != nil ? "arrow.down.circle.fill" : "arrow.down.circle")
                                .foregroundStyle(GestorDescargas.compartido.estaDescargado(idMedio: idCanonicoEpisodio) != nil ? Color.acentoTurquesa : .white)
                                .padding(12)
                                .tarjetaAmatista(radioEsquina: 10)
                        }
                        .accessibilityLabel("Descargar episodio")

                        Button {
                            alternarEpisodioVisto()
                        } label: {
                            Image(systemName: estaVisto ? "checkmark.circle.fill" : "checkmark.circle")
                                .foregroundStyle(estaVisto ? Color.acentoTurquesa : .white)
                                .padding(12)
                                .tarjetaAmatista(radioEsquina: 10)
                        }
                        .accessibilityLabel(estaVisto ? "Desmarcar episodio visto" : "Marcar episodio como visto")
                    }
                    .padding(.top, 4)

                    if !streamsPropios.isEmpty {
                        Button {
                            Task { await cargarFuentesYMostrar() }
                        } label: {
                            Label("Elegir otra fuente", systemImage: "list.bullet.rectangle")
                                .font(.caption.bold())
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .foregroundStyle(Color.textoPrincipal)
                                .tarjetaAmatista(radioEsquina: 10)
                        }
                        .buttonStyle(.plain)
                    }

                    if let avisoEstado {
                        Text(avisoEstado)
                            .font(.caption)
                            .foregroundStyle(Color.acentoTurquesa)
                    }

                    if let sinopsis = episodio.sinopsis, !sinopsis.isEmpty {
                        Text(sinopsis)
                            .font(.subheadline)
                            .foregroundStyle(Color.textoSecundario)
                            .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
        .background(Color.fondoOscuro)
        .navigationTitle("\(prefijoTemporada)\(episodio.numeroTemporada) E\(episodio.numeroEpisodio)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                BotonDispositivosCast()
            }
        }
        .sheet(isPresented: $mostrarHojaStreams) {
            HojaSelectorFuentes(
                titulo: "\(nombreSerie) - \(prefijoTemporada)\(episodio.numeroTemporada)E\(episodio.numeroEpisodio)",
                streams: streams,
                estaCargando: estaCargandoStreams,
                alSeleccionar: { opcion in
                    Task { await reproducirOpcion(opcion) }
                },
                alDescargar: { opcion in
                    Task { await descargarOpcion(opcion) }
                }
            )
        }
        .alertasPermisosDescarga(
            mostrarBloqueado: $mostrarAlertaPermisoBloqueado,
            mostrarDesactivadoPerfil: $mostrarAlertaActivarPermisoPerfil,
            mostrarNotificaciones: $mostrarDialogoNotificaciones,
            alActivarPerfil: {
                let opcion = opcionPendienteDescarga
                let directa = reanudarDescargaDirectaTrasPermiso
                opcionPendienteDescarga = nil
                reanudarDescargaDirectaTrasPermiso = false
                Task {
                    await GestorPermisoAlmacenamiento.compartido.establecerPreferencia(true)
                    guard GestorPermisoAlmacenamiento.compartido.estaConcedido else {
                        avisoEstado = GestorIdioma.compartido.texto("Sin permiso de almacenamiento no se pueden descargar contenidos.")
                        return
                    }
                    if let opcion {
                        await descargarOpcion(opcion)
                    } else if directa {
                        await descargarEpisodioDirectamente()
                    }
                }
            },
            alCancelarPermiso: {
                opcionPendienteDescarga = nil
                reanudarDescargaDirectaTrasPermiso = false
                avisoEstado = GestorIdioma.compartido.texto("Sin permiso de almacenamiento no se pueden descargar contenidos.")
            }
        )
        .task {
            await GestorPermisoAlmacenamiento.compartido.actualizarEstadoPermiso()
            let claveEp = "S\(episodio.numeroTemporada)E\(episodio.numeroEpisodio)"
            let remotos = await supabase.fuenteVistos.obtenerEpisodiosVistos(idTmdbSerie: idTmdbSerie)
            estaVisto = AlmacenLocal.compartido.esEpisodioVisto(idEpisodio: idCanonicoEpisodio) || remotos.contains(claveEp)
            if let idNumerico = Int(idTmdbSerie) {
                idImdb = try? await ClienteTmdb.compartido.obtenerIdImdb(idTmdb: idNumerico, esSerie: true)
                await precargarStreamsPropios(idTmdb: idNumerico)
            }
        }
    }

    /**
     * Consulta los streams propios registrados en Supabase para este episodio y los guarda para reproducción directa.
     *
     * @param idTmdb Identificador numérico TMDB de la serie.
     */
    private func precargarStreamsPropios(idTmdb: Int) async {
        guard let propios = try? await supabase.obtenerStreamsPropios(
            idImdb: idImdb,
            idTmdb: idTmdb,
            tipoMedio: "serie",
            temporada: episodio.numeroTemporada,
            episodio: episodio.numeroEpisodio
        ) else { return }

        streamsPropios = MapeadorJsonSupabase.mapearStreamsPropios(propios)
    }

    /**
     * Alterna el estado de visto del episodio actual y sincroniza el siguiente episodio o el final de la serie.
     */
    private func alternarEpisodioVisto() {
        estaVisto.toggle()
        let nuevoEstado = estaVisto
        Task {
            if nuevoEstado, let idNum = Int(idTmdbSerie) {
                await RepositorioMultimedia.compartido.procesarEpisodioCompletado(
                    idTmdbSerie: idNum,
                    tituloSerie: nombreSerie,
                    urlPoster: urlPoster,
                    temporada: episodio.numeroTemporada,
                    episodio: episodio.numeroEpisodio,
                    idMedioOriginal: idTmdbSerie
                )
                await EstadoInicio.compartido.actualizarContinuarViendo()
            } else {
                AlmacenLocal.compartido.establecerEpisodioVisto(idEpisodio: idCanonicoEpisodio, visto: nuevoEstado)
                await supabase.fuenteVistos.marcarEpisodioVisto(
                    idTmdbSerie: idTmdbSerie,
                    temporada: episodio.numeroTemporada,
                    episodio: episodio.numeroEpisodio,
                    visto: nuevoEstado
                )
            }
        }
        avisoEstado = GestorIdioma.compartido.texto(nuevoEstado ? "Episodio marcado como visto." : "Episodio quitado de vistos.")
    }

    /**
     * Reproduce directamente el archivo descargado o el stream propio de Supabase; si no existen, abre el selector de fuentes.
     */
    private func reproducirORecargarFuentes() async {
        if let descargaLocal = GestorDescargas.compartido.estaDescargado(idMedio: idCanonicoEpisodio),
           let urlLocal = GestorDescargas.compartido.urlArchivoLocal(para: descargaLocal) {
            let posicionGuardada = await RepositorioMultimedia.compartido.obtenerPosicionGuardadaMs(
                idMedio: idTmdbSerie,
                temporada: episodio.numeroTemporada,
                episodio: episodio.numeroEpisodio
            )
            enrutador.abrirReproductor(
                DatosReproduccion(
                    urlVideo: urlLocal.absoluteString,
                    titulo: "\(nombreSerie) - \(prefijoTemporada)\(episodio.numeroTemporada)E\(episodio.numeroEpisodio)",
                    urlsAlternativas: [],
                    urlPoster: urlPoster,
                    idMedio: idTmdbSerie,
                    tipoMedio: "serie",
                    posicionInicialMs: posicionGuardada,
                    idImdbSerie: idImdb,
                    idTmdbSerie: Int(idTmdbSerie),
                    numeroTemporada: episodio.numeroTemporada,
                    numeroEpisodio: episodio.numeroEpisodio,
                    tituloSerie: nombreSerie
                )
            )
            return
        }

        if let primero = streamsPropios.first {
            streams = streamsPropios
            await reproducirOpcion(primero)
            return
        }

        await cargarFuentesYMostrar()
    }

    /**
     * Comprueba el permiso real de almacenamiento multimedia en iOS (PHPhotoLibrary).
     * Lanza el diálogo nativo de iOS si aún no se solicitó; si está bloqueado en iOS o desactivado en Perfil, presenta la alerta adecuada.
     *
     * @param opcion Opción de stream pendiente si se inició desde el selector.
     * @param directa Indica si se inició desde el botón de descarga directa.
     * @return true si el permiso está concedido y se puede descargar; false en caso contrario.
     */
    private func asegurarPermisoAlmacenamiento(opcion: OpcionStream?, directa: Bool) async -> Bool {
        let resultado = await GestorPermisoAlmacenamiento.compartido.verificarParaAccion()
        switch resultado {
        case .concedido:
            return true
        case .denegadoEnPopup:
            avisoEstado = GestorIdioma.compartido.texto("Sin permiso de almacenamiento no se pueden descargar contenidos.")
            return false
        case .bloqueadoEnSistema, .desactivadoEnPerfil:
            opcionPendienteDescarga = opcion
            reanudarDescargaDirectaTrasPermiso = directa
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
     * Descarga directamente el episodio verificando primero el permiso real de almacenamiento en iOS.
     */
    private func descargarEpisodioDirectamente() async {
        guard await asegurarPermisoAlmacenamiento(opcion: nil, directa: true) else {
            return
        }
        if let propio = streamsPropios.first(where: { $0.urlVideo.hasPrefix("http") }) {
            await descargarOpcion(propio)
        } else {
            await cargarFuentesYMostrar()
        }
    }

    /**
     * Abre la hoja selectora de fuentes y busca streams disponibles para la temporada y episodio actuales.
     */
    private func cargarFuentesYMostrar() async {
        mostrarHojaStreams = true
        estaCargandoStreams = true
        streams = await ResolutorStreams.compartido.obtenerFuentes(
            idImdb: idImdb,
            idTmdb: Int(idTmdbSerie),
            esSerie: true,
            temporada: episodio.numeroTemporada,
            episodio: episodio.numeroEpisodio,
            claveRealDebrid: supabase.claveRealDebrid
        )
        estaCargandoStreams = false
    }

    /**
     * Resuelve el enlace seleccionado (usando Real-Debrid si es magnet) y lanza el reproductor para el episodio.
     *
     * @param opcion Fuente OpcionStream elegida por el usuario en la hoja de selección o stream propio directo.
     */
    private func reproducirOpcion(_ opcion: OpcionStream) async {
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

        let alternativas = streams.filter { $0.urlVideo.hasPrefix("http") && $0.urlVideo != urlFinal }.prefix(4).map(\.urlVideo)
        let posicionGuardada = await RepositorioMultimedia.compartido.obtenerPosicionGuardadaMs(
            idMedio: idTmdbSerie,
            temporada: episodio.numeroTemporada,
            episodio: episodio.numeroEpisodio
        )
        enrutador.abrirReproductor(
            DatosReproduccion(
                urlVideo: urlFinal,
                titulo: "\(nombreSerie) - \(prefijoTemporada)\(episodio.numeroTemporada)E\(episodio.numeroEpisodio)",
                urlsAlternativas: Array(alternativas),
                urlPoster: urlPoster,
                idMedio: idTmdbSerie,
                tipoMedio: "serie",
                posicionInicialMs: posicionGuardada,
                idImdbSerie: idImdb,
                idTmdbSerie: Int(idTmdbSerie),
                numeroTemporada: episodio.numeroTemporada,
                numeroEpisodio: episodio.numeroEpisodio,
                tituloSerie: nombreSerie
            )
        )
    }

    /**
     * Resuelve la URL de descarga del episodio (vía Real-Debrid si es magnet) y encola la descarga offline.
     *
     * @param opcion Fuente OpcionStream elegida para descargar.
     */
    private func descargarOpcion(_ opcion: OpcionStream) async {
        guard await asegurarPermisoAlmacenamiento(opcion: opcion, directa: false) else {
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

        let resultado = GestorDescargas.compartido.iniciarDescarga(
            idMedio: idCanonicoEpisodio,
            titulo: "\(nombreSerie) - \(prefijoTemporada)\(episodio.numeroTemporada)E\(episodio.numeroEpisodio)",
            subtexto: "\(opcion.calidad) • \(opcion.etiquetaIdioma)",
            urlPoster: episodio.urlImagen ?? urlPoster,
            urlVideo: urlFinal,
            tipo: "SERIE"
        )
        switch resultado {
        case .success:
            avisoEstado = GestorIdioma.compartido.texto("Descarga del episodio iniciada.")
            if mostrarHojaStreams {
                mostrarHojaStreams = false
                try? await Task.sleep(nanoseconds: 350_000_000)
            }
            if !GestorNotificacionesDescargas.compartido.dialogoPreferenciaMostrado {
                mostrarDialogoNotificaciones = true
            }
        case .failure(let error):
            avisoEstado = error.localizedDescription
        }
    }
}
