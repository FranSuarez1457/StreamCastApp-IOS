import SwiftUI

/// Fila visual de un episodio individual con miniatura, duración, insignia de visto, número, título y sinopsis resumida.
struct FilaEpisodio: View {
    let episodio: Episodio
    var estaVisto: Bool = false
    let alPulsar: () -> Void

    var body: some View {
        Button(action: alPulsar) {
            HStack(spacing: 12) {
                ZStack(alignment: .bottomTrailing) {
                    AsyncImage(url: URL(string: episodio.urlImagen ?? "")) { fase in
                        switch fase {
                        case .success(let imagen): imagen.resizable().scaledToFill()
                        default:
                            Rectangle()
                                .fill(Color.tarjetaOscuraElevada)
                                .overlay(Image(systemName: "play.rectangle").foregroundStyle(Color.textoSecundario))
                        }
                    }
                    .frame(width: 140, height: 80)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    if let duracion = episodio.duracion {
                        Text(duracion)
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.75))
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .padding(4)
                    }

                    if estaVisto {
                        VStack {
                            HStack {
                                Spacer()
                                ZStack {
                                    Circle()
                                        .fill(Color.black.opacity(0.82))
                                    Circle()
                                        .stroke(Color.white, lineWidth: 1.5)
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                                .frame(width: 24, height: 24)
                                .padding(6)
                            }
                            Spacer()
                        }
                    }
                }
                .frame(width: 140, height: 80)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text("\(episodio.numeroEpisodio). \(episodio.titulo)")
                            .font(.subheadline.bold())
                            .foregroundStyle(Color.textoPrincipal)
                            .lineLimit(2)
                        if estaVisto {
                            Text("Visto")
                                .font(.caption2.bold())
                                .foregroundStyle(Color.acentoTurquesa)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.acentoTurquesa.opacity(0.16))
                                .clipShape(Capsule())
                        }
                    }

                    if let sinopsis = episodio.sinopsis, !sinopsis.isEmpty {
                        Text(sinopsis)
                            .font(.caption)
                            .foregroundStyle(Color.textoSecundario)
                            .lineLimit(3)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .tarjetaAmatista(radioEsquina: 12)
        }
        .buttonStyle(.plain)
    }
}
