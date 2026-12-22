import SwiftUI

/// Pantalla Buscar / Explorar con buscador en vivo, fila de plataformas OTT y colecciones editoriales curadas.
struct PantallaBusqueda: View {
    @EnvironmentObject var enrutador: EnrutadorApp
    @ObservedObject private var estado = EstadoBusqueda.compartido
    @ObservedObject private var gestorIdioma = GestorIdioma.compartido
    @State private var tareaBusqueda: Task<Void, Never>? = nil
    @FocusState private var buscadorEnfocado: Bool

    private let columnas = [
        GridItem(.adaptive(minimum: 110), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Barra de búsqueda
                HStack(spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(Color.textoSecundario)
                        TextField("Buscar películas, series...", text: $estado.consulta)
                            .foregroundStyle(Color.textoPrincipal)
                            .autocorrectionDisabled()
                            .focused($buscadorEnfocado)
                            .submitLabel(.search)
                            .onSubmit {
                                buscadorEnfocado = false
                                if !estado.consulta.trimmingCharacters(in: .whitespaces).isEmpty {
                                    Task { await estado.ejecutarBusqueda(reiniciar: true) }
                                }
                            }
                            .onChange(of: estado.consulta) { nuevoValor in
                                tareaBusqueda?.cancel()
                                if nuevoValor.trimmingCharacters(in: .whitespaces).isEmpty {
                                    if estado.coleccionActiva == nil {
                                        estado.resultados = []
                                    }
                                } else {
                                    estado.coleccionActiva = nil
                                    tareaBusqueda = Task {
                                        try? await Task.sleep(nanoseconds: 350_000_000)
                                        if !Task.isCancelled {
                                            await estado.ejecutarBusqueda(reiniciar: true)
                                        }
                                    }
                                }
                            }
                        if !estado.consulta.isEmpty || estado.coleccionActiva != nil {
                            Button {
                                estado.consulta = ""
                                estado.coleccionActiva = nil
                                estado.resultados = []
                                buscadorEnfocado = false
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(Color.textoSecundario)
                            }
                            .accessibilityLabel(LocalizedStringKey("Limpiar búsqueda"))
                        }
                    }
                    .padding(12)
                    .tarjetaAmatista(radioEsquina: 12)

                    if buscadorEnfocado {
                        Button("Cancelar") {
                            buscadorEnfocado = false
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.acentoPrincipalResplandor)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: buscadorEnfocado)
                .padding(.horizontal, 16)

                Group {
                if estado.consulta.isEmpty && estado.coleccionActiva == nil {
                    // Plataformas
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Plataformas")
                            .font(.headline.bold())
                            .foregroundStyle(Color.textoPrincipal)
                            .padding(.horizontal, 16)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(Plataforma.todasLasPlataformas) { plataforma in
                                    TarjetaPlataforma(plataforma: plataforma) {
                                        enrutador.navegar(a: .catalogoPlataforma(plataforma: plataforma))
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }

                    // Categorías de colecciones
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(estado.categorias, id: \.self) { categoria in
                                Button {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        estado.categoriaSeleccionada = categoria
                                    }
                                } label: {
                                    Text(gestorIdioma.texto(categoria))
                                        .font(.caption.bold())
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(estado.categoriaSeleccionada == categoria ? Color.acentoPrincipal : Color.tarjetaOscura)
                                        .foregroundStyle(.white)
                                        .clipShape(Capsule())
                                        .contentShape(Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .zIndex(2)

                    // Cuadrícula de colecciones con imagen de fondo cinematográfica
                    let coleccionesVisibles = estado.colecciones.filter {
                        estado.categoriaSeleccionada == "Todos" || $0.categoria == estado.categoriaSeleccionada
                    }
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(coleccionesVisibles) { coleccion in
                            Button {
                                estado.coleccionActiva = coleccion
                                Task { await estado.ejecutarBusqueda(reiniciar: true) }
                            } label: {
                                TarjetaColeccionExplorar(coleccion: coleccion)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                } else {
                    // Resultados de búsqueda o colección
                    if let coleccion = estado.coleccionActiva {
                        HStack {
                            Text(gestorIdioma.texto(coleccion.titulo))
                                .font(.title3.bold())
                                .foregroundStyle(Color.textoPrincipal)
                            Spacer()
                            Button("Volver") {
                                estado.coleccionActiva = nil
                                estado.resultados = []
                            }
                            .font(.subheadline)
                            .foregroundStyle(Color.acentoPrincipalResplandor)
                        }
                        .padding(.horizontal, 16)
                    }

                    HStack(spacing: 8) {
                        ForEach(["Todo", "Películas", "Series"], id: \.self) { filtro in
                            Button {
                                withAnimation(.easeInOut(duration: 0.2)) {
                                    estado.tipoFiltroSeleccionado = filtro
                                }
                            } label: {
                                Text(gestorIdioma.texto(filtro))
                                    .font(.caption.bold())
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(estado.tipoFiltroSeleccionado == filtro ? Color.acentoPrincipalBrillante : Color.tarjetaOscura)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .zIndex(2)

                    LazyVGrid(columns: columnas, spacing: 16) {
                        ForEach(estado.resultadosFiltrados, id: \.claveIdentidadUnica) { elemento in
                            TarjetaPosterMultimedia(elemento: elemento, ancho: 110) {
                                enrutador.navegar(a: .detalleMultimedia(elemento))
                            }
                            .onAppear {
                                if elemento.claveIdentidadUnica == estado.resultadosFiltrados.last?.claveIdentidadUnica {
                                    Task { await estado.ejecutarBusqueda(reiniciar: false) }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)

                    if estado.estaCargando {
                        ProgressView()
                            .tint(.acentoPrincipalBrillante)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                }
                }
                .simultaneousGesture(TapGesture().onEnded {
                    if buscadorEnfocado {
                        buscadorEnfocado = false
                    }
                })
            }
            .padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.fondoOscuro)
        .navigationTitle("Explorar")
        .navigationBarTitleDisplayMode(.inline)
    }
}
