import SwiftUI

/// Pantalla que muestra el historial de películas y series marcadas como vistas por la cuenta activa.
struct PantallaVistos: View {
    @EnvironmentObject var enrutador: EnrutadorApp
    @EnvironmentObject var supabase: ClienteSupabase
    @ObservedObject private var estadoPerfil = EstadoPerfil.compartido
    @ObservedObject private var gestorIdioma = GestorIdioma.compartido

    @State private var elementos: [ElementoMultimedia] = []
    @State private var tipoSeleccionado = "Todo"
    @State private var estaCargando = true
    @State private var elementoAEliminar: ElementoMultimedia? = nil

    private let columnas = [GridItem(.adaptive(minimum: 110), spacing: 12)]

    /**
     * Filtra el historial de títulos vistos según el selector segmentado ("Todo", "Películas" o "Series").
     *
     * @return Arreglo de ElementoMultimedia vistos correspondientes al tipo elegido.
     */
    private var elementosFiltrados: [ElementoMultimedia] {
        switch tipoSeleccionado {
        case "Películas": return elementos.filter { $0.esPelicula }
        case "Series": return elementos.filter { $0.esSerie }
        default: return elementos
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            Picker("Tipo", selection: $tipoSeleccionado) {
                ForEach(["Todo", "Películas", "Series"], id: \.self) { Text(gestorIdioma.texto($0)) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)

            if estaCargando && elementos.isEmpty {
                Spacer()
                ProgressView().tint(.acentoPrincipalBrillante)
                Spacer()
            } else if elementosFiltrados.isEmpty {
                Spacer()
                Text("No hay títulos marcados como vistos.")
                    .foregroundStyle(Color.textoSecundario)
                Spacer()
            } else {
                ScrollView {
                    LazyVGrid(columns: columnas, spacing: 16) {
                        ForEach(elementosFiltrados, id: \.claveIdentidadUnica) { elemento in
                            TarjetaPosterMultimedia(elemento: elemento, ancho: 110) {
                                enrutador.navegar(a: .detalleMultimedia(elemento))
                            }
                            .contextMenu {
                                Button(role: .destructive) {
                                    elementoAEliminar = elemento
                                } label: {
                                    Label("Quitar de vistos", systemImage: "trash")
                                }
                            }
                        }
                    }
                    .padding(16)
                }
                .refreshable {
                    await recargarVistos()
                }
            }
        }
        .background(Color.fondoOscuro)
        .navigationTitle("Vistos")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await recargarVistos()
        }
        .onAppear {
            Task { await recargarVistos() }
        }
        .alert("Quitar de vistos", isPresented: Binding(
            get: { elementoAEliminar != nil },
            set: { if !$0 { elementoAEliminar = nil } }
        )) {
            Button("Quitar", role: .destructive) {
                if let elemento = elementoAEliminar {
                    Task { await eliminarElementoVisto(elemento) }
                }
            }
            Button("Cancelar", role: .cancel) {}
        }
    }

    /**
     * Descarga desde Supabase el historial actualizado de títulos vistos de la cuenta activa y sincroniza EstadoPerfil.
     */
    private func recargarVistos() async {
        if elementos.isEmpty {
            estaCargando = true
        }
        let obtenidos = (try? await ContenedorDependencias.compartido.obtenerVistos.ejecutar()) ?? estadoPerfil.listaVistos
        elementos = obtenidos
        estadoPerfil.listaVistos = obtenidos
        estaCargando = false
    }

    /**
     * Elimina un título del historial de vistos en Supabase y actualiza inmediatamente la vista y el contador del perfil.
     *
     * @param elemento Elemento ElementoMultimedia seleccionado para retirar de vistos.
     */
    private func eliminarElementoVisto(_ elemento: ElementoMultimedia) async {
        do {
            try await supabase.eliminarVisto(idMedio: elemento.claveRemota, titulo: elemento.titulo)
            withAnimation {
                elementos.removeAll { $0.coincideCon(elemento) }
                estadoPerfil.listaVistos.removeAll { $0.coincideCon(elemento) }
            }
        } catch {
            await recargarVistos()
        }
    }
}
