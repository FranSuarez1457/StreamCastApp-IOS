import SwiftUI

/// Pantalla dedicada de modo sin conexión (iPhone/iPad) que muestra únicamente el contenido descargado localmente.
struct PantallaSinConexionDescargas: View {
    @EnvironmentObject var enrutador: EnrutadorApp
    @ObservedObject private var gestor = GestorDescargas.compartido
    @ObservedObject private var gestorIdioma = GestorIdioma.compartido
    @State private var elementoAEliminar: ElementoDescarga? = nil

    private var descargasCompletadas: [ElementoDescarga] {
        gestor.descargas.filter { elemento in
            elemento.estado == .completada && gestor.urlArchivoLocal(para: elemento) != nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HStack(spacing: 10) {
                    Image("app_logo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 30, height: 30)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    Text("Cineteca")
                        .font(.title3.bold())
                        .foregroundStyle(Color.textoPrincipal)
                }

                Spacer()

                HStack(spacing: 6) {
                    Image(systemName: "wifi.slash")
                        .font(.caption.bold())
                        .foregroundStyle(Color.acentoPrincipalResplandor)
                    Text("Modo sin conexión")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.textoPrincipal)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Color.tarjetaOscuraElevada)
                .overlay(
                    Capsule()
                        .stroke(Color.acentoPrincipal.opacity(0.45), lineWidth: 1)
                )
                .clipShape(Capsule())
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)

            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color.acentoPrincipal.opacity(0.18))
                        .frame(width: 40, height: 40)
                    Image(systemName: "wifi.slash")
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.acentoPrincipalResplandor)
                }

                Text("Te has quedado sin conexión, disfruta de tu contenido descargado")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.textoPrincipal)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.tarjetaOscuraElevada)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.acentoPrincipal.opacity(0.4), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.horizontal, 16)

            if descargasCompletadas.isEmpty {
                Spacer()
                VStack(spacing: 12) {
                    Image(systemName: "arrow.down.circle")
                        .font(.system(size: 48))
                        .foregroundStyle(Color.acentoPrincipalResplandor)
                    Text("No tienes contenido descargado")
                        .font(.headline.bold())
                        .foregroundStyle(Color.textoPrincipal)
                        .multilineTextAlignment(.center)
                    Text("Cuando recuperes la conexión, descarga películas o episodios para disfrutarlos aquí sin internet.")
                        .font(.subheadline)
                        .foregroundStyle(Color.textoSecundario)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }
                .frame(maxWidth: .infinity)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(descargasCompletadas) { elemento in
                            if let urlLocal = gestor.urlArchivoLocal(para: elemento) {
                                HStack(spacing: 12) {
                                    ZStack {
                                        AsyncImage(url: URL(string: elemento.urlPoster ?? "")) { fase in
                                            switch fase {
                                            case .success(let imagen):
                                                imagen.resizable().scaledToFill()
                                            default:
                                                Rectangle().fill(Color.tarjetaOscuraElevada)
                                            }
                                        }
                                        Color.black.opacity(0.3)
                                        Image(systemName: "play.fill")
                                            .font(.title3)
                                            .foregroundStyle(.white)
                                    }
                                    .frame(width: 66, height: 92)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(elemento.titulo)
                                            .font(.subheadline.bold())
                                            .foregroundStyle(Color.textoPrincipal)
                                            .lineLimit(2)
                                        if let subtexto = elemento.subtexto, !subtexto.isEmpty {
                                            Text(subtexto)
                                                .font(.caption)
                                                .foregroundStyle(Color.textoSecundario)
                                                .lineLimit(1)
                                        }
                                        HStack(spacing: 5) {
                                            Image(systemName: "checkmark.circle.fill")
                                                .font(.caption2)
                                                .foregroundStyle(Color.acentoTurquesa)
                                            Text(GestorDescargas.formatearBytes(elemento.bytesTotales))
                                                .font(.caption2.weight(.medium))
                                                .foregroundStyle(Color.acentoTurquesa)
                                        }
                                    }

                                    Spacer()

                                    Button(role: .destructive) {
                                        elementoAEliminar = elemento
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(Color.acentoSecundario)
                                            .padding(8)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(LocalizedStringKey("Eliminar descarga"))
                                }
                                .padding(10)
                                .tarjetaAmatista(radioEsquina: 12)
                                .contentShape(Rectangle())
                                .onTapGesture {
                                    reproducirDescargaLocal(elemento: elemento, urlLocal: urlLocal)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.fondoOscuro.ignoresSafeArea())
        .onAppear {
            gestor.actualizarDescargas()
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

    private func reproducirDescargaLocal(elemento: ElementoDescarga, urlLocal: URL) {
        Task {
            let posicionGuardada = await RepositorioMultimedia.compartido.obtenerPosicionGuardadaMs(idMedio: elemento.idMedio)
            enrutador.abrirReproductor(
                DatosReproduccion(
                    urlVideo: urlLocal.absoluteString,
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
    }
}
