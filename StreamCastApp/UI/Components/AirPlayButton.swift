import SwiftUI
import AVKit

struct AirPlayButton: UIViewRepresentable {
    var tintColor: UIColor = .white
    var activeTintColor: UIColor = UIColor(red: 1.0, green: 0.55, blue: 0.0, alpha: 1.0)

    /**
     * Crea y configura el selector nativo AVRoutePickerView de UIKit priorizando dispositivos de vídeo AirPlay.
     *
     * @param context Contexto de representación UIViewRepresentable proporcionado por SwiftUI.
     * @return Instancia configurada de AVRoutePickerView.
     */
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = tintColor
        picker.activeTintColor = activeTintColor
        picker.prioritizesVideoDevices = true
        return picker
    }

    /**
     * Actualiza los colores de tinte del selector AirPlay cuando cambian las propiedades de la vista SwiftUI.
     *
     * @param uiView Instancia existente de AVRoutePickerView.
     * @param context Contexto de representación UIViewRepresentable.
     */
    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
        uiView.tintColor = tintColor
        uiView.activeTintColor = activeTintColor
    }
}

/// Botón unificado de envío a pantalla (Google Cast / Chromecast + AirPlay)
struct CastDeviceButton: View {
    @ObservedObject private var castManager = CastManager.shared
    @State private var showSheet = false

    var body: some View {
        Button {
            castManager.startDiscovery()
            showSheet = true
        } label: {
            Image(systemName: castManager.isAnyCastActive ? "tv.badge.wifi.fill" : "tv.badge.wifi")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(castManager.isAnyCastActive ? Color.castOrange : Color.white)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Enviar pantalla (Google Cast y AirPlay)")
        .sheet(isPresented: $showSheet) {
            CastDevicesSheet()
        }
    }
}

/// Hoja modal para descubrir y conectar dispositivos Google Cast (Chromecast / Google TV) y AirPlay
struct CastDevicesSheet: View {
    @ObservedObject private var castManager = CastManager.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                // Sección Google Cast / Chromecast
                Section {
                    if castManager.castDevices.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                ProgressView()
                                    .tint(.primaryAccentBright)
                                Text("Buscando dispositivos Google Cast...")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Color.textPrimary)
                            }
                            Text("Asegúrate de que tu Chromecast o Google TV esté en la misma red Wi-Fi y de haber permitido el acceso a la red local.")
                                .font(.caption)
                                .foregroundStyle(Color.textSecondary)
                        }
                        .padding(.vertical, 6)
                        .listRowBackground(Color.darkCard)
                    } else {
                        ForEach(castManager.castDevices) { device in
                            let isSelected = castManager.activeCastDevice?.id == device.id
                            Button {
                                if isSelected {
                                    castManager.disconnectChromecast()
                                } else {
                                    castManager.selectDevice(device)
                                }
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "tv.fill")
                                        .font(.title3)
                                        .foregroundStyle(isSelected ? Color.accentTeal : Color.primaryAccentBright)
                                        .frame(width: 30)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(device.name)
                                            .font(.subheadline.bold())
                                            .foregroundStyle(Color.textPrimary)
                                        Text(isSelected ? "Conectado (Google Cast)" : "Google Cast / Chromecast")
                                            .font(.caption)
                                            .foregroundStyle(isSelected ? Color.accentTeal : Color.textSecondary)
                                    }

                                    Spacer()

                                    if isSelected {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(Color.accentTeal)
                                    }
                                }
                                .padding(.vertical, 4)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .listRowBackground(Color.darkCard)
                        }
                    }

                    if let active = castManager.activeCastDevice {
                        Button(role: .destructive) {
                            castManager.disconnectChromecast()
                            dismiss()
                        } label: {
                            Label("Desconectar de \(active.name)", systemImage: "xmark.circle.fill")
                                .font(.subheadline.bold())
                        }
                        .listRowBackground(Color.darkCard)
                    }
                } header: {
                    HStack {
                        Text("Google Cast (Chromecast / Google TV)")
                        Spacer()
                        Button {
                            castManager.refreshDiscovery()
                        } label: {
                            Label("Actualizar", systemImage: "arrow.clockwise")
                                .font(.caption2.bold())
                                .foregroundStyle(Color.primaryAccentGlow)
                        }
                    }
                }

                // Sección AirPlay nativa de Apple
                Section("AirPlay (Apple TV / Smart TV)") {
                    HStack(spacing: 12) {
                        AirPlayButton()
                            .frame(width: 32, height: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Seleccionar dispositivo AirPlay")
                                .font(.subheadline.bold())
                                .foregroundStyle(Color.textPrimary)
                            Text(castManager.connectedDeviceName ?? "Toca el icono de AirPlay para emitir pantalla o audio")
                                .font(.caption)
                                .foregroundStyle(castManager.isExternalPlaybackActive ? Color.castOrange : Color.textSecondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(Color.darkCard)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.darkBackground)
            .navigationTitle("Enviar pantalla")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            castManager.startDiscovery()
        }
    }
}
