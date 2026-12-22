import SwiftUI

/// Representa una pista seleccionable de audio o subtítulos dentro del reproductor VLC.
struct OpcionPistaReproductor: Identifiable, Hashable {
    let id: String
    let indicePista: Int32
    let nombre: String
    let estaSeleccionada: Bool
}

/// Hoja modal en dos columnas para elegir pista de audio y subtítulos durante la reproducción.
typealias HojaAudioSubtitulos = DialogoAudioSubtitulos
struct DialogoAudioSubtitulos: View {
    let pistasAudio: [OpcionPistaReproductor]
    let pistasSubtitulos: [OpcionPistaReproductor]
    let alSeleccionarAudio: (OpcionPistaReproductor) -> Void
    let alSeleccionarSubtitulo: (OpcionPistaReproductor?) -> Void

    @Environment(\.dismiss) private var cerrar

    var body: some View {
        NavigationStack {
            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("AUDIO")
                        .font(.caption.bold())
                        .foregroundStyle(Color.acentoPrincipalResplandor)
                    List(pistasAudio) { pista in
                        Button {
                            alSeleccionarAudio(pista)
                            cerrar()
                        } label: {
                            HStack {
                                Text(pista.nombre)
                                    .foregroundStyle(Color.textoPrincipal)
                                Spacer()
                                if pista.estaSeleccionada {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.acentoPrincipalBrillante)
                                }
                            }
                        }
                        .listRowBackground(Color.tarjetaOscura)
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("SUBTÍTULOS")
                        .font(.caption.bold())
                        .foregroundStyle(Color.acentoPrincipalResplandor)
                    List {
                        Button {
                            alSeleccionarSubtitulo(nil)
                            cerrar()
                        } label: {
                            HStack {
                                Text("Desactivados")
                                    .foregroundStyle(Color.textoPrincipal)
                                Spacer()
                                if pistasSubtitulos.allSatisfy({ !$0.estaSeleccionada }) {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(Color.acentoPrincipalBrillante)
                                }
                            }
                        }
                        .listRowBackground(Color.tarjetaOscura)

                        ForEach(pistasSubtitulos) { pista in
                            Button {
                                alSeleccionarSubtitulo(pista)
                                cerrar()
                            } label: {
                                HStack {
                                    Text(pista.nombre)
                                        .foregroundStyle(Color.textoPrincipal)
                                    Spacer()
                                    if pista.estaSeleccionada {
                                        Image(systemName: "checkmark")
                                            .foregroundStyle(Color.acentoPrincipalBrillante)
                                    }
                                }
                            }
                            .listRowBackground(Color.tarjetaOscura)
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .padding()
            .background(Color.fondoOscuro)
            .navigationTitle("Audio y Subtítulos")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { cerrar() }
                }
            }
        }
    }
}
