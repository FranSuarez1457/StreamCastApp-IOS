import SwiftUI

/// Punto de entrada principal de la app que inyecta el entorno de idioma (Locale) y decide entre PantallaLogin y ContenedorPrincipal.
@main
struct AplicacionStreamCast: App {
    @UIApplicationDelegateAdaptor(DelegadoAplicacion.self) private var delegadoApp
    @StateObject private var supabase = ClienteSupabase.compartido
    @StateObject private var enrutador = EnrutadorApp()
    @StateObject private var red = MonitorRed.compartido
    @StateObject private var idioma = GestorIdioma.compartido

    var body: some Scene {
        WindowGroup {
            Group {
                if supabase.sesionIniciada {
                    ContenedorPrincipal()
                        .environmentObject(enrutador)
                        .environmentObject(supabase)
                        .environmentObject(red)
                        .environmentObject(idioma)
                } else {
                    PantallaLogin()
                        .environmentObject(supabase)
                        .environmentObject(idioma)
                }
            }
            .environment(\.locale, idioma.localeActual)
            .id(idioma.codigoEfectivo)
            .preferredColorScheme(.dark)
            .tint(.acentoPrincipalBrillante)
        }
    }
}
