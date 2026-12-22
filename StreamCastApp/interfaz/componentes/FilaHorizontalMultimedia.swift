import SwiftUI

/// Carrusel horizontal con título de sección para mostrar filas de películas o series.
struct FilaHorizontalMultimedia: View {
    let titulo: String
    let elementos: [ElementoMultimedia]
    let alPulsarElemento: (ElementoMultimedia) -> Void

    var body: some View {
        if !elementos.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(LocalizedStringKey(titulo))
                    .font(.headline.bold())
                    .foregroundStyle(Color.textoPrincipal)
                    .padding(.horizontal, 16)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(elementos, id: \.claveIdentidadUnica) { elemento in
                            TarjetaPosterMultimedia(elemento: elemento) {
                                alPulsarElemento(elemento)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
    }
}
