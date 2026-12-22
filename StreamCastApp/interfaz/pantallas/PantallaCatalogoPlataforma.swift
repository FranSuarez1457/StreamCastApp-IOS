import SwiftUI

/// Pantalla de catálogo paginado filtrado para una plataforma OTT concreta (Netflix, Max, Disney+, etc.) en España.
struct PantallaCatalogoPlataforma: View {
    let plataforma: Plataforma
    @EnvironmentObject var enrutador: EnrutadorApp
    @ObservedObject private var gestorIdioma = GestorIdioma.compartido

    @State private var tipoSeleccionado = "Todo"
    @State private var generoSeleccionado = "Todos los géneros"
    @State private var elementos: [ElementoMultimedia] = []
    @State private var pagina = 1
    @State private var estaCargando = false
    @State private var esUltimaPagina = false

    private let columnas = [GridItem(.adaptive(minimum: 110), spacing: 12)]
    private let generos = [
        "Todos los géneros", "Acción", "Aventura", "Animación", "Comedia",
        "Crimen", "Documental", "Drama", "Familia", "Fantasía", "Misterio", "Terror"
    ]

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Picker("Tipo", selection: $tipoSeleccionado) {
                    ForEach(["Todo", "Películas", "Series"], id: \.self) { Text(gestorIdioma.texto($0)) }
                }
                .pickerStyle(.segmented)
                .onChange(of: tipoSeleccionado) { _ in
                    Task { await cargar(reiniciar: true) }
                }

                Menu {
                    ForEach(generos, id: \.self) { genero in
                        Button(gestorIdioma.texto(genero)) {
                            generoSeleccionado = genero
                            Task { await cargar(reiniciar: true) }
                        }
                    }
                } label: {
                    Image(systemName: "tag")
                        .padding(8)
                        .tarjetaAmatista(radioEsquina: 8)
                }
                .accessibilityLabel(LocalizedStringKey("Filtrar por género"))
            }
            .padding(.horizontal, 16)

            ScrollView {
                LazyVGrid(columns: columnas, spacing: 16) {
                    ForEach(elementos, id: \.claveIdentidadUnica) { elemento in
                        TarjetaPosterMultimedia(elemento: elemento, ancho: 110) {
                            enrutador.navegar(a: .detalleMultimedia(elemento))
                        }
                        .onAppear {
                            if elemento.claveIdentidadUnica == elementos.last?.claveIdentidadUnica {
                                Task { await cargar(reiniciar: false) }
                            }
                        }
                    }
                }
                .padding(16)

                if estaCargando {
                    ProgressView().tint(.acentoPrincipalBrillante).padding()
                }
            }
        }
        .background(Color.fondoOscuro)
        .navigationTitle(plataforma.nombre)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if elementos.isEmpty {
                await cargar(reiniciar: true)
            }
        }
    }

    /**
     * Carga una página del catálogo de la plataforma OTT aplicando el filtro de tipo y género seleccionados.
     *
     * @param reiniciar Si es true reinicia la lista y vuelve a la página 1.
     */
    private func cargar(reiniciar: Bool) async {
        if reiniciar {
            pagina = 1
            esUltimaPagina = false
            elementos = []
        }
        guard !estaCargando && !esUltimaPagina else { return }
        estaCargando = true
        if let obtenidos = try? await ClienteTmdb.compartido.obtenerCatalogoFiltrado(
            idProveedor: plataforma.idProveedor,
            filtroTipo: tipoSeleccionado,
            nombreGenero: generoSeleccionado,
            pagina: pagina
        ) {
            if obtenidos.isEmpty {
                esUltimaPagina = true
            } else {
                let claves = Set(elementos.map(\.claveIdentidadUnica))
                elementos.append(contentsOf: obtenidos.filter { !claves.contains($0.claveIdentidadUnica) })
                pagina += 1
            }
        }
        estaCargando = false
    }
}
