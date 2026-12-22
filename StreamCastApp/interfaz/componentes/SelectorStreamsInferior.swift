import SwiftUI

/// Hoja modal con filtros rápidos para elegir una fuente de vídeo o iniciar su descarga.
typealias HojaSelectorFuentes = SelectorStreamsInferior
struct SelectorStreamsInferior: View {
    let titulo: String
    let streams: [OpcionStream]
    let estaCargando: Bool
    let alSeleccionar: (OpcionStream) -> Void
    var alDescargar: ((OpcionStream) -> Void)? = nil

    @State private var filtroSeleccionado = "Todos"
    @ObservedObject private var gestorIdioma = GestorIdioma.compartido
    @Environment(\.dismiss) private var cerrar

    private let filtros = ["Todos", "Real-Debrid", "Español", "VOSE", "4K / 1080p", "Peerflix", "Torrentio"]

    /**
     * Filtra las fuentes disponibles según el criterio activo (Real-Debrid, idioma, calidad o proveedor).
     *
     * @return Arreglo de OpcionStream que coinciden con el filtro seleccionado.
     */
    private var streamsFiltrados: [OpcionStream] {
        streams.filter { stream in
            switch filtroSeleccionado {
            case "Real-Debrid": return stream.esRealDebrid
            case "Español": return stream.etiquetaIdioma.contains("Castellano") || stream.etiquetaIdioma.contains("Dual") || stream.etiquetaIdioma.contains("Latino")
            case "VOSE": return stream.etiquetaIdioma.contains("VOSE")
            case "4K / 1080p": return stream.calidad.contains("4K") || stream.calidad.contains("1080p")
            case "Peerflix": return stream.nombreAddon == "Peerflix"
            case "Torrentio": return stream.nombreAddon == "Torrentio"
            default: return true
            }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(filtros, id: \.self) { filtro in
                            Button {
                                filtroSeleccionado = filtro
                            } label: {
                                Text(gestorIdioma.texto(filtro))
                                    .font(.caption.bold())
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(filtroSeleccionado == filtro ? Color.acentoPrincipal : Color.tarjetaOscura)
                                    .foregroundStyle(.white)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }

                if estaCargando {
                    Spacer()
                    ProgressView("Buscando fuentes...")
                        .tint(.acentoPrincipalBrillante)
                        .foregroundStyle(Color.textoSecundario)
                    Spacer()
                } else if streamsFiltrados.isEmpty {
                    Spacer()
                    Text("No hay fuentes para el filtro seleccionado.")
                        .foregroundStyle(Color.textoSecundario)
                    Spacer()
                } else {
                    List {
                        ForEach(streamsFiltrados) { stream in
                            TarjetaFuenteStream(
                                stream: stream,
                                alReproducir: {
                                    cerrar()
                                    alSeleccionar(stream)
                                },
                                alDescargar: alDescargar.map { accion in { accion(stream) } }
                            )
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color.fondoOscuro)
            .navigationTitle(GestorIdioma.compartido.texto("fuentes_contador_formato", Int64(streams.count)))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    BotonDispositivosCast()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { cerrar() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
