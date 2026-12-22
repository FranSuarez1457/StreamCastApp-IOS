import SwiftUI

/// Tarjeta individual que representa una fuente de reproducción con calidad, idioma, tamaño y acciones.
struct TarjetaFuenteStream: View {
    let stream: OpcionStream
    let alReproducir: () -> Void
    let alDescargar: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(stream.calidad)
                    .font(.caption2.bold())
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(stream.calidad.contains("4K") ? Color.acentoSecundario : Color.acentoPrincipal)
                    .foregroundStyle(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 5))

                if stream.esRealDebrid {
                    Text("RD+")
                        .font(.caption2.bold())
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.acentoTurquesa)
                        .foregroundStyle(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                }

                if !stream.etiquetaIdioma.isEmpty {
                    Text(stream.etiquetaIdioma)
                        .font(.caption2)
                        .foregroundStyle(Color.amarilloOro)
                }

                Spacer()

                if !stream.tamanoArchivo.isEmpty {
                    Text(stream.tamanoArchivo)
                        .font(.caption2)
                        .foregroundStyle(Color.textoSecundario)
                }
            }

            Text(stream.nombreServidor)
                .font(.subheadline.bold())
                .foregroundStyle(Color.textoPrincipal)
                .lineLimit(1)

            if !stream.descripcion.isEmpty {
                Text(stream.descripcion)
                    .font(.caption)
                    .foregroundStyle(Color.textoSecundario)
                    .lineLimit(2)
            }

            HStack {
                Button(action: alReproducir) {
                    Label("Reproducir", systemImage: "play.fill")
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.acentoPrincipalBrillante)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                if let alDescargar, (stream.urlVideo.hasPrefix("http") || !stream.hashInfo.isEmpty) {
                    Button(action: alDescargar) {
                        Label("Descargar", systemImage: "arrow.down.circle")
                            .font(.caption.bold())
                            .foregroundStyle(Color.textoPrincipal)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Color.tarjetaOscuraElevada)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
        }
        .padding(12)
        .tarjetaAmatista(radioEsquina: 12)
    }
}
