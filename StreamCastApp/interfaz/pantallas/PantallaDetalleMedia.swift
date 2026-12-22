import SwiftUI

/// Pantalla declarativa de ficha de película o serie respaldada por VistaModeloDetalleMedia.
struct PantallaDetalleMedia: View {
    let elemento: ElementoMultimedia

    @EnvironmentObject var enrutador: EnrutadorApp
    @StateObject private var vistaModelo: VistaModeloDetalleMedia

    /**
     * Inicializa la vista de detalle creando su VistaModeloDetalleMedia asociado al título recibido.
     *
     * @param elemento Película o serie ElementoMultimedia a presentar.
     */
    init(elemento: ElementoMultimedia) {
        self.elemento = elemento
        _vistaModelo = StateObject(wrappedValue: VistaModeloDetalleMedia(elemento: elemento))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // Cabecera panorámica de fondo
                GeometryReader { geometria in
                    ZStack(alignment: .bottomLeading) {
                        AsyncImage(url: URL(string: elemento.urlFondo ?? elemento.urlPoster ?? "")) { fase in
                            switch fase {
                            case .success(let imagen): imagen.resizable().scaledToFill()
                            default: Rectangle().fill(Color.tarjetaOscura)
                            }
                        }
                        .frame(width: geometria.size.width, height: 260)
                        .clipped()

                        LinearGradient(
                            colors: [.clear, Color.fondoOscuro.opacity(0.8), Color.fondoOscuro],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(width: geometria.size.width, height: 260)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(vistaModelo.tituloVisible)
                                .font(.title.bold())
                                .foregroundStyle(Color.textoPrincipal)

                            HStack(spacing: 10) {
                                if !vistaModelo.anio.isEmpty { Text(vistaModelo.anio) }
                                if !vistaModelo.textoDuracion.isEmpty { Text(vistaModelo.textoDuracion) }
                                if !vistaModelo.textoValoracion.isEmpty {
                                    Text("★ \(vistaModelo.textoValoracion)")
                                        .foregroundStyle(Color.amarilloOro)
                                        .bold()
                                }
                            }
                            .font(.caption)
                            .foregroundStyle(Color.textoSecundario)

                            if !vistaModelo.generos.isEmpty {
                                Text(vistaModelo.generos)
                                    .font(.caption)
                                    .foregroundStyle(Color.acentoPrincipalResplandor)
                            }
                        }
                        .padding(16)
                        .frame(width: geometria.size.width, alignment: .leading)
                    }
                }
                .frame(height: 260)

                // Botones principales (Reproducir, Descargar película, Favorito, Visto, Añadir a lista)
                HStack(spacing: 10) {
                    Button {
                        Task { await vistaModelo.cargarFuentesOReproducirOffline(enrutador: enrutador) }
                    } label: {
                        Label(
                            LocalizedStringKey(elemento.esPelicula ? "Reproducir" : (vistaModelo.streamsPropiosDisponibles.isEmpty ? "Ver fuentes" : "Reproducir")),
                            systemImage: "play.fill"
                        )
                        .font(.subheadline.bold())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.acentoPrincipalBrillante)
                        .foregroundStyle(.white)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    if elemento.esPelicula {
                        Button {
                            Task { await vistaModelo.descargarPeliculaDirectamente() }
                        } label: {
                            Image(systemName: vistaModelo.estaDescargadaLocalmente ? "arrow.down.circle.fill" : "arrow.down.circle")
                                .foregroundStyle(vistaModelo.estaDescargadaLocalmente ? Color.acentoTurquesa : .white)
                                .padding(12)
                                .tarjetaAmatista(radioEsquina: 10)
                        }
                        .accessibilityLabel("Descargar película")
                    }

                    Button {
                        Task { await vistaModelo.alternarFavorito() }
                    } label: {
                        Image(systemName: vistaModelo.esFavorito ? "heart.fill" : "heart")
                            .foregroundStyle(vistaModelo.esFavorito ? Color.acentoSecundario : .white)
                            .padding(12)
                            .tarjetaAmatista(radioEsquina: 10)
                    }
                    .accessibilityLabel(LocalizedStringKey(vistaModelo.esFavorito ? "Quitar de Mi Lista" : "Añadir a Mi Lista"))

                    Button {
                        Task { await vistaModelo.alternarVisto() }
                    } label: {
                        Image(systemName: vistaModelo.estaVisto ? "checkmark.circle.fill" : "checkmark.circle")
                            .foregroundStyle(vistaModelo.estaVisto ? Color.acentoTurquesa : .white)
                            .padding(12)
                            .tarjetaAmatista(radioEsquina: 10)
                    }
                    .accessibilityLabel(LocalizedStringKey(vistaModelo.estaVisto ? "Quitar de vistos" : "Marcar como visto"))

                    Button {
                        Task { await vistaModelo.abrirHojaAgregarALista() }
                    } label: {
                        Image(systemName: "text.badge.plus")
                            .foregroundStyle(.white)
                            .padding(12)
                            .tarjetaAmatista(radioEsquina: 10)
                    }
                    .accessibilityLabel(LocalizedStringKey("Añadir a lista"))
                }
                .padding(.horizontal, 16)

                if !vistaModelo.streamsPropiosDisponibles.isEmpty {
                    Button {
                        Task { await vistaModelo.abrirSelectorFuentes() }
                    } label: {
                        Label("Elegir otra fuente", systemImage: "list.bullet.rectangle")
                            .font(.caption.bold())
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 9)
                            .foregroundStyle(Color.textoPrincipal)
                            .tarjetaAmatista(radioEsquina: 10)
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 16)
                }

                if let avisoEstado = vistaModelo.avisoEstado {
                    Text(avisoEstado)
                        .font(.caption)
                        .foregroundStyle(Color.acentoTurquesa)
                        .padding(.horizontal, 16)
                }

                if !vistaModelo.sinopsis.isEmpty {
                    Text(vistaModelo.sinopsis)
                        .font(.subheadline)
                        .foregroundStyle(Color.textoSecundario)
                        .padding(.horizontal, 16)
                }

                if !vistaModelo.proveedores.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(vistaModelo.proveedores, id: \.self) { proveedor in
                                Text(proveedor)
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.tarjetaOscuraElevada)
                                    .foregroundStyle(Color.textoPrincipal)
                                    .clipShape(Capsule())
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }

                if elemento.esSerie {
                    VStack(alignment: .leading, spacing: 12) {
                        if !vistaModelo.titulosTemporadas.isEmpty {
                            Picker("Temporada", selection: $vistaModelo.temporadaSeleccionada) {
                                ForEach(1...vistaModelo.titulosTemporadas.count, id: \.self) { indice in
                                    Text(GestorIdioma.compartido.texto("temporada_numero_formato", Int64(indice))).tag(indice)
                                }
                            }
                            .pickerStyle(.menu)
                            .padding(.horizontal, 16)
                            .onChange(of: vistaModelo.temporadaSeleccionada) { nuevaTemporada in
                                Task { await vistaModelo.cargarEpisodiosTemporada(nuevaTemporada) }
                            }
                        }

                        LazyVStack(spacing: 10) {
                            ForEach(vistaModelo.episodios) { episodio in
                                FilaEpisodio(
                                    episodio: episodio,
                                    estaVisto: vistaModelo.episodiosVistos.contains(episodio.id)
                                ) {
                                    let idSerieTexto = vistaModelo.idTmdbResuelto.map(String.init) ?? elemento.id
                                    enrutador.navegar(a: .detalleEpisodio(
                                        nombreSerie: vistaModelo.tituloVisible,
                                        idTmdbSerie: idSerieTexto,
                                        urlPoster: elemento.urlPoster,
                                        episodio: episodio
                                    ))
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }

                if !vistaModelo.recomendaciones.isEmpty {
                    FilaHorizontalMultimedia(titulo: "Sugerencias similares", elementos: vistaModelo.recomendaciones) { recomendado in
                        enrutador.navegar(a: .detalleMultimedia(recomendado))
                    }
                }
            }
            .padding(.bottom, 30)
        }
        .background(Color.fondoOscuro)
        .navigationTitle(vistaModelo.tituloVisible)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                BotonDispositivosCast()
            }
        }
        .sheet(isPresented: $vistaModelo.mostrarHojaStreams) {
            HojaSelectorFuentes(
                titulo: vistaModelo.tituloVisible,
                streams: vistaModelo.streams,
                estaCargando: vistaModelo.estaCargandoStreams,
                alSeleccionar: { opcion in
                    Task { await vistaModelo.reproducirOpcionStream(opcion, enrutador: enrutador) }
                },
                alDescargar: elemento.esPelicula ? { opcion in
                    Task { await vistaModelo.descargarOpcionStream(opcion) }
                } : nil
            )
        }
        .sheet(isPresented: $vistaModelo.mostrarHojaAgregarALista) {
            NavigationStack {
                List(vistaModelo.listasUsuario) { lista in
                    Button(lista.nombre) {
                        Task { await vistaModelo.agregarALista(lista) }
                    }
                    .listRowBackground(Color.tarjetaOscura)
                }
                .scrollContentBackground(.hidden)
                .background(Color.fondoOscuro)
                .navigationTitle("Añadir a lista")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Cerrar") { vistaModelo.mostrarHojaAgregarALista = false }
                    }
                }
            }
            .presentationDetents([.medium])
        }
        .alertasPermisosDescarga(
            mostrarBloqueado: $vistaModelo.mostrarAlertaPermisoBloqueado,
            mostrarDesactivadoPerfil: $vistaModelo.mostrarAlertaActivarPermisoPerfil,
            mostrarNotificaciones: $vistaModelo.solicitarPreferenciaNotificaciones,
            alActivarPerfil: {
                Task { await vistaModelo.confirmarPermisoAlmacenamientoYReanudar() }
            },
            alCancelarPermiso: {
                vistaModelo.rechazarPermisoAlmacenamiento()
            }
        )
        .onAppear {
            vistaModelo.actualizarEpisodiosVistos()
            Task { await GestorPermisoAlmacenamiento.compartido.actualizarEstadoPermiso() }
        }
        .task(id: elemento.claveIdentidadUnica) {
            await vistaModelo.cargarTodosLosDetalles()
        }
    }
}
