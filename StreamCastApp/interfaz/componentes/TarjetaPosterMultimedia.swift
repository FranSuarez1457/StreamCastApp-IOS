import SwiftUI

/// Tarjeta vertical reutilizable con póster, insignia de valoración y título para películas y series.
struct TarjetaPosterMultimedia: View {
    let elemento: ElementoMultimedia
    var ancho: CGFloat = 120
    let alPulsar: () -> Void

    var body: some View {
        Button(action: alPulsar) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    AsyncImage(url: URL(string: elemento.urlPoster ?? "")) { fase in
                        switch fase {
                        case .success(let imagen):
                            imagen.resizable().scaledToFill()
                        case .failure:
                            Rectangle()
                                .fill(Color.tarjetaOscura)
                                .overlay(Image(systemName: "film").foregroundStyle(Color.textoSecundario))
                        default:
                            Rectangle()
                                .fill(Color.tarjetaOscura)
                                .overlay(ProgressView().tint(.acentoPrincipal))
                        }
                    }
                    .frame(width: ancho, height: ancho * 1.5)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .allowsHitTesting(false)

                    if let valoracion = elemento.valoracion, !valoracion.isEmpty {
                        Text("★ \(valoracion)")
                            .font(.caption2.bold())
                            .foregroundStyle(Color.amarilloOro)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.75))
                            .clipShape(Capsule())
                            .padding(6)
                    }
                }

                Text(elemento.titulo)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.textoPrincipal)
                    .lineLimit(1)
                    .frame(width: ancho, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
