import SwiftUI

/// Hoja modal que muestra los títulos contenidos en una lista personalizada con soporte de navegación y eliminación.
struct HojaDetalleListaPersonalizada: View {
    let lista: RegistroListaUsuario
    let elementos: [ElementoMultimedia]
    let puedeEditar: Bool
    let alSeleccionarElemento: (ElementoMultimedia) -> Void
    let alEliminarElemento: (ElementoMultimedia) -> Void
    let alCerrar: () -> Void
    @ObservedObject private var gestorIdioma = GestorIdioma.compartido

    var body: some View {
        NavigationStack {
            Group {
                if elementos.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "film.stack")
                            .font(.system(size: 40))
                            .foregroundStyle(Color.acentoPrincipalResplandor)
                        Text("Esta lista no tiene películas ni series todavía.")
                            .font(.subheadline)
                            .foregroundStyle(Color.textoSecundario)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(elementos, id: \.claveIdentidadUnica) { elemento in
                            HStack(spacing: 12) {
                                Button {
                                    alSeleccionarElemento(elemento)
                                } label: {
                                    HStack(spacing: 12) {
                                        AsyncImage(url: URL(string: elemento.urlPoster ?? "")) { fase in
                                            switch fase {
                                            case .success(let imagen): imagen.resizable().scaledToFill()
                                            default: Rectangle().fill(Color.tarjetaOscuraElevada)
                                            }
                                        }
                                        .frame(width: 44, height: 64)
                                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                        .allowsHitTesting(false)

                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(elemento.titulo)
                                                .font(.subheadline.bold())
                                                .foregroundStyle(Color.textoPrincipal)
                                                .lineLimit(2)

                                            HStack(spacing: 8) {
                                                if let anio = elemento.anio, !anio.isEmpty {
                                                    Text(anio)
                                                        .font(.caption2)
                                                        .foregroundStyle(Color.textoSecundario)
                                                }
                                                if let valoracion = elemento.valoracion, !valoracion.isEmpty {
                                                    Text("★ \(valoracion)")
                                                        .font(.caption2.bold())
                                                        .foregroundStyle(Color.amarilloOro)
                                                }
                                            }
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                if puedeEditar {
                                    Button(role: .destructive) {
                                        alEliminarElemento(elemento)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.subheadline)
                                            .foregroundStyle(Color.acentoSecundario)
                                            .padding(8)
                                            .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(gestorIdioma.texto("quitar_de_lista_formato", elemento.titulo, lista.nombre))
                                }
                            }
                            .listRowBackground(Color.tarjetaOscura)
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                if puedeEditar {
                                    Button(role: .destructive) {
                                        alEliminarElemento(elemento)
                                    } label: {
                                        Label("Eliminar", systemImage: "trash")
                                    }
                                }
                            }
                            .contextMenu {
                                if puedeEditar {
                                    Button(role: .destructive) {
                                        alEliminarElemento(elemento)
                                    } label: {
                                        Label("Quitar de la lista", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color.fondoOscuro)
            .navigationTitle(lista.nombre)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar", action: alCerrar)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
