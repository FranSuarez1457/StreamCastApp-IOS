import SwiftUI

/// Hoja modal de filtros del catálogo general (ordenación, género, plataforma y festividad).
struct HojaFiltrosCatalogo: View {
    @ObservedObject var estado: EstadoCatalogo
    let alAplicar: () -> Void
    @Environment(\.dismiss) private var cerrar
    @ObservedObject private var gestorIdioma = GestorIdioma.compartido

    var body: some View {
        NavigationStack {
            Form {
                Picker("Ordenar por", selection: $estado.ordenSeleccionado) {
                    ForEach(estado.opcionesOrden, id: \.self) { Text(gestorIdioma.texto($0)) }
                }
                Picker("Género", selection: $estado.generoSeleccionado) {
                    ForEach(estado.opcionesGenero, id: \.self) { Text(gestorIdioma.texto($0)) }
                }
                Picker("Plataforma", selection: $estado.plataformaSeleccionada) {
                    ForEach(estado.opcionesPlataforma, id: \.self) { Text(gestorIdioma.texto($0)) }
                }
                Picker("Festividad", selection: $estado.festividadSeleccionada) {
                    ForEach(estado.opcionesFestividad, id: \.self) { Text(gestorIdioma.texto($0)) }
                }

                Button("Restablecer filtros", role: .destructive) {
                    estado.ordenSeleccionado = estado.opcionesOrden[0]
                    estado.generoSeleccionado = estado.opcionesGenero[0]
                    estado.plataformaSeleccionada = estado.opcionesPlataforma[0]
                    estado.festividadSeleccionada = estado.opcionesFestividad[0]
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.fondoOscuro)
            .navigationTitle("Filtros")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancelar") { cerrar() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Aplicar") {
                        cerrar()
                        alAplicar()
                    }
                    .bold()
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
