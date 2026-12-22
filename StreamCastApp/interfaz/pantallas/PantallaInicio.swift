import SwiftUI

/// Pantalla principal Inicio con banner personalizado, Continuar viendo, Recomendados para ti, Porque viste, listas y populares.
struct PantallaInicio: View {
    @EnvironmentObject var enrutador: EnrutadorApp
    @EnvironmentObject var supabase: ClienteSupabase
    @EnvironmentObject var monitorRed: MonitorRed
    @Environment(\.scenePhase) private var faseEscena
    @ObservedObject private var estado = EstadoInicio.compartido

    var body: some View {
        Group {
            if let error = estado.mensajeError, !estado.haCargado {
                VistaSinConexion(mensaje: error) {
                    Task { await estado.cargarSiEsNecesario(forzar: true) }
                }
            } else if estado.estaCargando && !estado.haCargado {
                ProgressView("Cargando Cineteca...")
                    .tint(.acentoPrincipalBrillante)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.fondoOscuro)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 24) {
                        BannerPrincipalTendencias(
                            elementos: estado.bannerTendencias,
                            textoInsignia: estado.etiquetaBanner
                        ) { elemento in
                            enrutador.navegar(a: .detalleMultimedia(elemento))
                        }

                        FilaContinuarViendo(
                            elementos: estado.continuarViendo,
                            alReanudar: { entidad in
                                let tipoNormalizado = ElementoMultimedia.normalizarTipoMedio(entidad.tipo)
                                let esSerie = tipoNormalizado == "serie"
                                let idTmdbExtraido = ElementoMultimedia.extraerIdTmdb(desde: entidad.idMedio)
                                let posicionReanudacionMs = entidad.posicionActualMs > 0
                                    ? entidad.posicionActualMs
                                    : Int64(entidad.minutoActual) * 60_000
                                if let urlVideo = entidad.urlVideo, !urlVideo.isEmpty {
                                    enrutador.abrirReproductor(
                                        DatosReproduccion(
                                            urlVideo: urlVideo,
                                            titulo: entidad.titulo ?? "Reproduciendo",
                                            urlsAlternativas: [],
                                            urlPoster: entidad.urlPoster,
                                            idMedio: entidad.idMedio,
                                            tipoMedio: tipoNormalizado,
                                            posicionInicialMs: posicionReanudacionMs,
                                            idImdbSerie: nil,
                                            idTmdbSerie: idTmdbExtraido,
                                            numeroTemporada: entidad.temporada,
                                            numeroEpisodio: entidad.episodio,
                                            tituloSerie: esSerie ? entidad.titulo : nil
                                        )
                                    )
                                } else {
                                    enrutador.navegar(a: .detalleMultimedia(
                                        ElementoMultimedia(
                                            id: entidad.idMedio,
                                            titulo: entidad.titulo ?? "",
                                            tipo: tipoNormalizado,
                                            urlPoster: entidad.urlPoster,
                                            enlace: entidad.idMedio
                                        )
                                    ))
                                }
                            },
                            alEliminar: { entidad in
                                Task {
                                    await RepositorioMultimedia.compartido.quitarDeContinuarViendo(idMedio: entidad.idMedio)
                                    await estado.actualizarContinuarViendo()
                                }
                            }
                        )

                        if !estado.recomendadosParaTi.isEmpty {
                            FilaHorizontalMultimedia(titulo: "Recomendados para ti", elementos: estado.recomendadosParaTi) { elemento in
                                enrutador.navegar(a: .detalleMultimedia(elemento))
                            }
                        }

                        ForEach(estado.filasPorqueViste) { fila in
                            FilaHorizontalMultimedia(titulo: fila.titulo, elementos: fila.elementos) { elemento in
                                enrutador.navegar(a: .detalleMultimedia(elemento))
                            }
                        }

                        FilaHorizontalMultimedia(titulo: "Películas Populares", elementos: estado.peliculasPopulares) { elemento in
                            enrutador.navegar(a: .detalleMultimedia(elemento))
                        }

                        FilaHorizontalMultimedia(titulo: "Series Populares", elementos: estado.seriesPopulares) { elemento in
                            enrutador.navegar(a: .detalleMultimedia(elemento))
                        }

                        ForEach(estado.recomendacionesListas) { fila in
                            FilaHorizontalMultimedia(titulo: fila.titulo, elementos: fila.elementos) { elemento in
                                enrutador.navegar(a: .detalleMultimedia(elemento))
                            }
                        }

                        FilaHorizontalMultimedia(titulo: "Joyas Aclamadas", elementos: estado.peliculasMejorValoradas) { elemento in
                            enrutador.navegar(a: .detalleMultimedia(elemento))
                        }
                    }
                    .padding(.bottom, 28)
                }
                .background(Color.fondoOscuro)
                .refreshable {
                    await estado.cargarSiEsNecesario(forzar: true)
                }
            }
        }
        .task(id: supabase.idUsuario) {
            await estado.cargarSiEsNecesario(forzar: !estado.haCargado)
        }
        .onAppear {
            if estado.haCargado {
                Task { await estado.actualizarContinuarViendo() }
            }
        }
        .onChange(of: faseEscena) { fase in
            if fase == .active && estado.haCargado {
                Task { await estado.actualizarContinuarViendo() }
            }
        }
        .onReceive(monitorRed.redRestaurada) { _ in
            if !estado.haCargado {
                Task { await estado.cargarSiEsNecesario(forzar: true) }
            }
        }
    }
}
