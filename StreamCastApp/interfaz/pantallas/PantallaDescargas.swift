import SwiftUI

/// Pantalla de descargas offline que muestra el espacio libre, el progreso y la reproducción local desde el minuto guardado.
struct PantallaDescargas: View {
    @EnvironmentObject var enrutador: EnrutadorApp
    @Environment(\.scenePhase) private var faseEscena
    @StateObject private var gestor = GestorDescargas.compartido
    @ObservedObject private var gestorIdioma = GestorIdioma.compartido
    @ObservedObject private var permisoAlmacenamiento = GestorPermisoAlmacenamiento.compartido
    @State private var elementoAEliminar: ElementoDescarga? = nil
    @State private var avisoExportacion: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if permisoAlmacenamiento.estaConcedido, let libres = gestor.bytesDisponiblesAlmacenamiento() {
                HStack {
                    Text(gestorIdioma.texto("espacio_libre_formato", GestorDescargas.formatearBytes(libres)))
                    Spacer()
                    if !gestor.descargas.isEmpty {
                        Text(gestorIdioma.texto("descargas_guardadas_plural", Int64(gestor.descargas.count)))
                    }
                }
                .font(.caption)
                .foregroundStyle(Color.textoSecundario)
                .padding(.horizontal, 16)
                .padding(.top, 8)
            }

            if let avisoExportacion {
                Text(avisoExportacion)
                    .font(.caption)
                    .foregroundStyle(Color.acentoTurquesa)
                    .padding(.horizontal, 16)
            }

            if !permisoAlmacenamiento.estaConcedido {
                Spacer()
                VStack(spacing: 14) {
                    Image(systemName: "externaldrive.badge.questionmark")
                        .font(.system(size: 46))
                        .foregroundStyle(Color.amarilloOro)
                    Text("Permiso de almacenamiento requerido")
                        .font(.headline.bold())
                        .foregroundStyle(Color.textoPrincipal)
                        .multilineTextAlignment(.center)
                    Text("Para consultar el espacio disponible del dispositivo y descargar contenido sin conexión, debes conceder permiso de almacenamiento explícitamente.")
                        .font(.caption)
                        .foregroundStyle(Color.textoSecundario)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                    BotonAccionPermiso(
                        gestor: permisoAlmacenamiento,
                        tituloSolicitar: "Solicitar permiso de almacenamiento"
                    )
                }
                .frame(maxWidth: .infinity)
                Spacer()
            } else if gestor.descargas.isEmpty {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 46))
                        .foregroundStyle(Color.acentoPrincipalResplandor)
                    Text("No tienes descargas guardadas")
                        .foregroundStyle(Color.textoSecundario)
                }
                .frame(maxWidth: .infinity)
                Spacer()
            } else {
                List {
                    ForEach(gestor.descargas) { elemento in
                        HStack(spacing: 12) {
                            AsyncImage(url: URL(string: elemento.urlPoster ?? "")) { fase in
                                switch fase {
                                case .success(let imagen): imagen.resizable().scaledToFill()
                                default: Rectangle().fill(Color.tarjetaOscuraElevada)
                                }
                            }
                            .frame(width: 60, height: 85)
                            .clipShape(RoundedRectangle(cornerRadius: 8))

                            VStack(alignment: .leading, spacing: 4) {
                                Text(elemento.titulo)
                                    .font(.subheadline.bold())
                                    .foregroundStyle(Color.textoPrincipal)
                                if let subtexto = elemento.subtexto {
                                    Text(subtexto).font(.caption).foregroundStyle(Color.textoSecundario)
                                }

                                switch elemento.estado {
                                case .descargando:
                                    ProgressView(value: elemento.fraccionProgreso)
                                        .tint(.acentoPrincipalBrillante)
                                    Text(gestorIdioma.texto("descargando_formato", Int64(elemento.fraccionProgreso * 100)))
                                        .font(.caption2)
                                        .foregroundStyle(Color.acentoPrincipalResplandor)
                                case .completada:
                                    let fechaTexto = gestorIdioma.formatearFecha(elemento.creadoEn)
                                    let detalle = fechaTexto.isEmpty
                                        ? GestorDescargas.formatearBytes(elemento.bytesTotales)
                                        : "\(GestorDescargas.formatearBytes(elemento.bytesTotales)) • \(fechaTexto)"
                                    Text(gestorIdioma.texto("completada_formato", detalle))
                                        .font(.caption2)
                                        .foregroundStyle(Color.acentoTurquesa)
                                case .fallida:
                                    Text("Error en la descarga")
                                        .font(.caption2)
                                        .foregroundStyle(Color.acentoSecundario)
                                case .pausada:
                                    Text("Pausada")
                                        .font(.caption2)
                                        .foregroundStyle(Color.amarilloOro)
                                }
                            }

                            Spacer()

                            if elemento.estado == .completada, let url = gestor.urlArchivoLocal(para: elemento) {
                                Button {
                                    Task {
                                        do {
                                            try await permisoAlmacenamiento.exportarVideoAFotos(urlArchivo: url)
                                            avisoExportacion = gestorIdioma.texto("Vídeo guardado en Fotos.")
                                        } catch {
                                            avisoExportacion = error.localizedDescription
                                        }
                                    }
                                } label: {
                                    Image(systemName: "square.and.arrow.down")
                                        .font(.title3)
                                        .foregroundStyle(Color.acentoTurquesa)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(LocalizedStringKey("Guardar en Fotos"))

                                Button {
                                    Task {
                                        let posicionGuardada = await RepositorioMultimedia.compartido.obtenerPosicionGuardadaMs(idMedio: elemento.idMedio)
                                        enrutador.abrirReproductor(
                                            DatosReproduccion(
                                                urlVideo: url.absoluteString,
                                                titulo: elemento.titulo,
                                                urlsAlternativas: [],
                                                urlPoster: elemento.urlPoster,
                                                idMedio: elemento.idMedio,
                                                tipoMedio: ElementoMultimedia.normalizarTipoMedio(elemento.tipo),
                                                posicionInicialMs: posicionGuardada,
                                                idImdbSerie: nil,
                                                idTmdbSerie: ElementoMultimedia.extraerIdTmdb(desde: elemento.idMedio),
                                                numeroTemporada: nil,
                                                numeroEpisodio: nil,
                                                tituloSerie: nil
                                            )
                                        )
                                    }
                                } label: {
                                    Image(systemName: "play.circle.fill")
                                        .font(.title2)
                                        .foregroundStyle(Color.acentoPrincipalBrillante)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(LocalizedStringKey("Reproducir"))
                            }

                            Button(role: .destructive) {
                                elementoAEliminar = elemento
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(Color.acentoSecundario)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(LocalizedStringKey("Eliminar descarga"))
                        }
                        .padding(8)
                        .tarjetaAmatista(radioEsquina: 12)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .background(Color.fondoOscuro)
        .navigationTitle("Descargas")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await permisoAlmacenamiento.asegurarParaPantalla()
        }
        .onChange(of: faseEscena) { fase in
            if fase == .active {
                Task { await permisoAlmacenamiento.actualizarEstadoPermiso() }
            }
        }
        .alert("Eliminar descarga", isPresented: Binding(
            get: { elementoAEliminar != nil },
            set: { if !$0 { elementoAEliminar = nil } }
        )) {
            Button("Eliminar", role: .destructive) {
                if let elemento = elementoAEliminar {
                    gestor.eliminarDescarga(elemento)
                }
            }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text(gestorIdioma.texto("confirmar_eliminar_descarga", elementoAEliminar?.titulo ?? ""))
        }
    }
}
