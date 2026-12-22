import SwiftUI

/// Contenedor principal de pestañas, barra de navegación adaptativa para iOS 26 y rutas de navegación globales.
struct ContenedorPrincipal: View {
    @EnvironmentObject var enrutador: EnrutadorApp
    @EnvironmentObject var supabase: ClienteSupabase
    @EnvironmentObject var red: MonitorRed

    /**
     * Devuelve el título de barra correspondiente a la pestaña activa para mostrarlo en el NavigationStack principal.
     *
     * @return Título visible para Buscar, Películas, Series o Perfil (vacío en Inicio donde se muestra el logotipo).
     */
    private var tituloBarraPestanaActiva: String {
        switch enrutador.pestanaSeleccionada {
        case .inicio: return ""
        case .buscar: return "Explorar"
        case .peliculas: return "Películas"
        case .series: return "Series"
        case .perfil: return "Perfil"
        }
    }

    var body: some View {
        Group {
            if !red.estaConectado {
                PantallaSinConexionDescargas()
            } else {
                NavigationStack(path: $enrutador.ruta) {
                    TabView(selection: $enrutador.pestanaSeleccionada) {
                        PantallaInicio()
                            .tabItem { Label(LocalizedStringKey(PestanaPrincipal.inicio.rawValue), systemImage: PestanaPrincipal.inicio.nombreIcono) }
                            .tag(PestanaPrincipal.inicio)

                        PantallaBusqueda()
                            .tabItem { Label(LocalizedStringKey(PestanaPrincipal.buscar.rawValue), systemImage: PestanaPrincipal.buscar.nombreIcono) }
                            .tag(PestanaPrincipal.buscar)

                        PantallaCatalogo(estado: EstadoCatalogo.peliculas)
                            .tabItem { Label(LocalizedStringKey(PestanaPrincipal.peliculas.rawValue), systemImage: PestanaPrincipal.peliculas.nombreIcono) }
                            .tag(PestanaPrincipal.peliculas)

                        PantallaCatalogo(estado: EstadoCatalogo.series)
                            .tabItem { Label(LocalizedStringKey(PestanaPrincipal.series.rawValue), systemImage: PestanaPrincipal.series.nombreIcono) }
                            .tag(PestanaPrincipal.series)

                        PantallaPerfil()
                            .tabItem { Label(LocalizedStringKey(PestanaPrincipal.perfil.rawValue), systemImage: PestanaPrincipal.perfil.nombreIcono) }
                            .tag(PestanaPrincipal.perfil)
                    }
                    .toolbarBackground(Color.fondoBarraInferior, for: .tabBar)
                    .toolbarBackground(.visible, for: .tabBar)
                    .navigationTitle(LocalizedStringKey(tituloBarraPestanaActiva))
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        if enrutador.pestanaSeleccionada == .inicio {
                            ToolbarItem(placement: .topBarLeading) {
                                Image("app_logo")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 28, height: 28)
                                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                            }
                            ToolbarItem(placement: .principal) {
                                Text("Cineteca")
                                    .font(.headline.bold())
                                    .foregroundStyle(Color.textoPrincipal)
                            }
                            ToolbarItem(placement: .topBarTrailing) {
                                BotonDispositivosCast()
                            }
                        }
                    }
                    .navigationDestination(for: RutaApp.self) { destino in
                        switch destino {
                        case .detalleMultimedia(let elemento):
                            PantallaDetalleMedia(elemento: elemento)
                        case .detalleEpisodio(let nombreSerie, let idTmdbSerie, let urlPoster, let episodio):
                            PantallaDetalleEpisodio(
                                nombreSerie: nombreSerie,
                                idTmdbSerie: idTmdbSerie,
                                urlPoster: urlPoster,
                                episodio: episodio
                            )
                        case .catalogoPlataforma(let plataforma):
                            PantallaCatalogoPlataforma(plataforma: plataforma)
                        case .listaVistos:
                            PantallaVistos()
                        case .descargas:
                            PantallaDescargas()
                        }
                    }
                }
            }
        }
        .fullScreenCover(item: $enrutador.datosReproductorActivo) { datos in
            PantallaReproductor(datos: datos)
                .environmentObject(enrutador)
        }
        .task(id: supabase.idUsuario) {
            await supabase.actualizarPerfilUsuario()
            await supabase.sincronizarPerfilesCuenta(mostrarSelector: true)
        }
        .fullScreenCover(
            isPresented: Binding(
                get: { supabase.mostrarSelectorPerfilInicial && red.estaConectado },
                set: { supabase.mostrarSelectorPerfilInicial = $0 }
            )
        ) {
            PantallaSelectorPerfilCuenta(
                perfiles: supabase.perfilesCuenta,
                idPerfilActivo: supabase.perfilActivo?.id,
                alSeleccionar: { perfil in
                    supabase.seleccionarPerfilActivo(perfil)
                },
                alGestionar: {
                    supabase.mostrarSelectorPerfilInicial = false
                    enrutador.pestanaSeleccionada = .perfil
                },
                permitirCerrar: supabase.perfilActivo != nil,
                alCerrar: {
                    supabase.mostrarSelectorPerfilInicial = false
                }
            )
        }
        .onChange(of: supabase.idUsuario) { _ in
            enrutador.volverARaiz()
            EstadoInicio.compartido.reiniciarPorCambioCuenta()
            EstadoPerfil.compartido.reiniciarPorCambioCuenta()
        }
    }
}
