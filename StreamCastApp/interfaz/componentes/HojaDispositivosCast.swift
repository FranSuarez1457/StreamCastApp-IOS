import SwiftUI

/// Hoja modal para descubrir, conectar y desconectar dispositivos Google Cast (Chromecast / Google TV) y AirPlay.
struct HojaDispositivosCast: View {
    @ObservedObject private var gestorCast = GestorCast.compartido
    @ObservedObject private var permisoRedLocal = GestorPermisoRedLocal.compartido
    @Environment(\.dismiss) private var cerrar
    @Environment(\.scenePhase) private var faseEscena

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if !permisoRedLocal.estaConcedido {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 10) {
                                Image(systemName: "wifi.exclamationmark")
                                    .font(.title3)
                                    .foregroundStyle(Color.amarilloOro)
                                Text("Permiso de red local requerido")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(Color.textoPrincipal)
                            }
                            Text("Cineteca necesita acceso a tu red local para descubrir dispositivos Google Cast (Chromecast / Google TV) en tu Wi-Fi.")
                                .font(.caption)
                                .foregroundStyle(Color.textoSecundario)

                            BotonAccionPermiso(
                                gestor: permisoRedLocal,
                                tituloSolicitar: "Solicitar permiso de red local",
                                tituloAlerta: "Acceso a red local",
                                descripcionAlerta: "Permite descubrir y enviar pantalla a dispositivos Google Cast y AirPlay en tu Wi-Fi.",
                                compacto: true
                            ) {
                                gestorCast.iniciarBusqueda()
                            }
                        }
                        .padding(.vertical, 6)
                        .listRowBackground(Color.tarjetaOscura)
                    } else if gestorCast.dispositivosCast.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                ProgressView().tint(.acentoPrincipalBrillante)
                                Text("Buscando dispositivos Google Cast...")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Color.textoPrincipal)
                            }
                            Text("Asegúrate de que tu Chromecast o Google TV esté en la misma red Wi-Fi y de haber permitido el acceso a la red local.")
                                .font(.caption)
                                .foregroundStyle(Color.textoSecundario)
                        }
                        .padding(.vertical, 6)
                        .listRowBackground(Color.tarjetaOscura)
                    } else {
                        ForEach(gestorCast.dispositivosCast) { dispositivo in
                            let estaSeleccionado = gestorCast.dispositivoCastActivo?.id == dispositivo.id
                            Button {
                                if estaSeleccionado {
                                    gestorCast.desconectarChromecast()
                                } else {
                                    gestorCast.seleccionarDispositivo(dispositivo)
                                }
                                cerrar()
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "tv.fill")
                                        .font(.title3)
                                        .foregroundStyle(estaSeleccionado ? Color.acentoTurquesa : Color.acentoPrincipalBrillante)
                                        .frame(width: 30)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(dispositivo.nombre)
                                            .font(.subheadline.bold())
                                            .foregroundStyle(Color.textoPrincipal)
                                        Text(LocalizedStringKey(estaSeleccionado ? "Conectado (Google Cast)" : "Google Cast / Chromecast"))
                                            .font(.caption)
                                            .foregroundStyle(estaSeleccionado ? Color.acentoTurquesa : Color.textoSecundario)
                                    }

                                    Spacer()

                                    if estaSeleccionado {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(Color.acentoTurquesa)
                                    }
                                }
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(Color.tarjetaOscura)
                        }
                    }

                    if let activo = gestorCast.dispositivoCastActivo {
                        Button(role: .destructive) {
                            gestorCast.desconectarChromecast()
                            cerrar()
                        } label: {
                            Label(GestorIdioma.compartido.texto("desconectar_de_formato", activo.nombre), systemImage: "xmark.circle.fill")
                                .font(.subheadline.bold())
                        }
                        .listRowBackground(Color.tarjetaOscura)
                    }
                } header: {
                    HStack {
                        Text("Google Cast (Chromecast / Google TV)")
                        Spacer()
                        Button {
                            Task {
                                if permisoRedLocal.estaConcedido {
                                    gestorCast.reiniciarBusqueda()
                                } else {
                                    await permisoRedLocal.establecerPreferencia(true)
                                    if permisoRedLocal.estaConcedido {
                                        gestorCast.reiniciarBusqueda()
                                    }
                                }
                            }
                        } label: {
                            Label("Actualizar", systemImage: "arrow.clockwise")
                                .font(.caption2.bold())
                                .foregroundStyle(Color.acentoPrincipalResplandor)
                        }
                    }
                }

                Section("AirPlay (Apple TV / Smart TV)") {
                    HStack(spacing: 12) {
                        BotonAirPlay().frame(width: 32, height: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Seleccionar dispositivo AirPlay")
                                .font(.subheadline.bold())
                                .foregroundStyle(Color.textoPrincipal)
                            Text(gestorCast.nombreDispositivoConectado ?? GestorIdioma.compartido.texto("Toca el icono de AirPlay para emitir pantalla o audio"))
                                .font(.caption)
                                .foregroundStyle(gestorCast.reproduccionExternaActiva ? Color.naranjaCast : Color.textoSecundario)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(Color.tarjetaOscura)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.fondoOscuro)
            .navigationTitle("Enviar pantalla")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { cerrar() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .task {
            if await permisoRedLocal.asegurarParaPantalla() {
                gestorCast.iniciarBusqueda()
            }
        }
        .onChange(of: faseEscena) { fase in
            if fase == .active {
                Task {
                    await permisoRedLocal.actualizarEstadoPermiso()
                    if permisoRedLocal.estaConcedido {
                        gestorCast.iniciarBusqueda()
                    }
                }
            }
        }
    }
}
