import SwiftUI

/// Banner panorámico rotatorio de tendencias con caché en memoria y pausa automática al salir de pantalla.
struct BannerPrincipalTendencias: View {
    let elementos: [ElementoMultimedia]
    var textoInsignia: String? = "TENDENCIAS HOY"
    let alPulsarElemento: (ElementoMultimedia) -> Void

    @State private var indiceActual = 0
    @State private var esVisible = false
    private let temporizador = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        if !elementos.isEmpty {
            GeometryReader { geometria in
                TabView(selection: $indiceActual) {
                    ForEach(Array(elementos.enumerated()), id: \.element.claveIdentidadUnica) { indice, elemento in
                        ZStack(alignment: .bottomLeading) {
                            ImagenBannerCacheada(cadenaUrl: elemento.urlFondo ?? elemento.urlPoster)
                                .frame(width: geometria.size.width, height: 320)
                                .clipped()

                            LinearGradient(
                                colors: [.clear, Color.fondoOscuro.opacity(0.65), Color.fondoOscuro],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(width: geometria.size.width, height: 320)

                            VStack(alignment: .leading, spacing: 6) {
                                if let textoInsignia {
                                    Text(LocalizedStringKey(textoInsignia))
                                        .font(.caption2.bold())
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.acentoSecundario)
                                        .clipShape(Capsule())
                                }
                                Text(elemento.titulo)
                                    .font(.title2.bold())
                                    .foregroundStyle(Color.textoPrincipal)
                                    .lineLimit(2)

                                HStack(spacing: 10) {
                                    if let anio = elemento.anio {
                                        Text(anio).font(.caption).foregroundStyle(Color.textoSecundario)
                                    }
                                    if let valoracion = elemento.valoracion {
                                        Text("★ \(valoracion)").font(.caption.bold()).foregroundStyle(Color.amarilloOro)
                                    }
                                    if let informacion = elemento.informacion {
                                        Text(informacion).font(.caption).foregroundStyle(Color.textoSecundario).lineLimit(1)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 38)
                            .frame(width: geometria.size.width, alignment: .leading)
                        }
                        .frame(width: geometria.size.width, height: 320)
                        .clipped()
                        .contentShape(Rectangle())
                        .onTapGesture { alPulsarElemento(elemento) }
                        .tag(indice)
                    }
                }
                .frame(width: geometria.size.width, height: 320)
                .tabViewStyle(.page(indexDisplayMode: .automatic))
            }
            .frame(height: 320)
            .onAppear { esVisible = true }
            .onDisappear { esVisible = false }
            .onReceive(temporizador) { _ in
                guard esVisible, elementos.count > 1 else { return }
                withAnimation {
                    indiceActual = (indiceActual + 1) % elementos.count
                }
            }
        }
    }
}
