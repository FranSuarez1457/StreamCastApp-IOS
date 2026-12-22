import SwiftUI

/// Pantalla reutilizable de catálogo paginado para Películas y Series con botón flotante circular de filtros.
struct PantallaCatalogo: View {
    @EnvironmentObject var enrutador: EnrutadorApp
    @ObservedObject var estado: EstadoCatalogo
    @State private var mostrarFiltros = false

    private let columnas = [GridItem(.adaptive(minimum: 110), spacing: 10)]

    /**
     * Calcula cuántos filtros de catálogo están modificados respecto a sus valores por defecto para mostrar la insignia en el botón flotante.
     *
     * @return Número entero de filtros activos (de 0 a 4).
     */
    private var cantidadFiltrosActivos: Int {
        var contador = 0
        if estado.ordenSeleccionado != estado.opcionesOrden[0] { contador += 1 }
        if estado.generoSeleccionado != estado.opcionesGenero[0] { contador += 1 }
        if estado.plataformaSeleccionada != estado.opcionesPlataforma[0] { contador += 1 }
        if estado.festividadSeleccionada != estado.opcionesFestividad[0] { contador += 1 }
        return contador
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let error = estado.mensajeError, estado.listaMultimedia.isEmpty {
                    VistaSinConexion(mensaje: error) {
                        Task { await estado.cargar(reiniciar: true) }
                    }
                } else {
                    ScrollView {
                        LazyVGrid(columns: columnas, spacing: 16) {
                            ForEach(estado.listaMultimedia, id: \.claveIdentidadUnica) { elemento in
                                TarjetaPosterMultimedia(elemento: elemento, ancho: 110) {
                                    enrutador.navegar(a: .detalleMultimedia(elemento))
                                }
                                .onAppear {
                                    if elemento.claveIdentidadUnica == estado.listaMultimedia.last?.claveIdentidadUnica {
                                        Task { await estado.cargar(reiniciar: false) }
                                    }
                                }
                            }
                        }
                        .padding(16)
                        .padding(.bottom, 80)

                        if estado.estaCargando {
                            ProgressView()
                                .tint(.acentoPrincipalBrillante)
                                .padding()
                        }
                    }
                    .background(Color.fondoOscuro)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Botón flotante redondo de filtros superpuesto al contenido
            Button {
                mostrarFiltros = true
            } label: {
                ZStack(alignment: .topTrailing) {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.acentoPrincipal, Color.acentoPrincipalBrillante],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 58, height: 58)
                        .overlay(
                            Image(systemName: "line.3.horizontal.decrease")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(.white)
                        )
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.22), lineWidth: 1.2)
                        )
                        .shadow(color: Color.acentoPrincipal.opacity(0.5), radius: 12, x: 0, y: 6)

                    if cantidadFiltrosActivos > 0 {
                        Text("\(cantidadFiltrosActivos)")
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .frame(width: 21, height: 21)
                            .background(Color.acentoSecundario)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(Color.fondoOscuro, lineWidth: 2))
                            .offset(x: 2, y: -2)
                    }
                }
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Filtros")
            .padding(.trailing, 20)
            .padding(.bottom, 22)
        }
        .background(Color.fondoOscuro)
        .navigationTitle(LocalizedStringKey(estado.esPelicula ? "Películas" : "Series"))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $mostrarFiltros) {
            HojaFiltrosCatalogo(estado: estado) {
                Task { await estado.cargar(reiniciar: true) }
            }
        }
        .task {
            if estado.listaMultimedia.isEmpty {
                await estado.cargar(reiniciar: true)
            }
        }
    }
}
