import Foundation
import SwiftUI

/// Idiomas soportados por la interfaz y el catálogo TMDB de StreamCastApp.
enum IdiomaApp: String, CaseIterable, Identifiable {
    case sistema = "system"
    case espanol = "es"
    case ingles = "en"

    /**
     * Identificador único del idioma para listas y selectores de SwiftUI.
     *
     * @return Código crudo del caso de idioma.
     */
    var id: String { rawValue }

    /**
     * Clave de localización correspondiente al nombre visible del idioma en la interfaz.
     *
     * @return Clave presente en Localizable.xcstrings.
     */
    var claveNombreVisible: String {
        switch self {
        case .sistema: return "idioma.sistema"
        case .espanol: return "idioma.espanol"
        case .ingles: return "idioma.ingles"
        }
    }
}

/// Gestor centralizado de internacionalización que coordina Localizable.xcstrings, Locale, TMDB y formatos de fechas/números.
@MainActor
final class GestorIdioma: ObservableObject {
    static let compartido = GestorIdioma()

    private let preferencias = UserDefaults.standard
    private let clavePreferenciaIdioma = "streamcast_idioma_app"

    @Published var idiomaSeleccionado: IdiomaApp {
        didSet {
            preferencias.set(idiomaSeleccionado.rawValue, forKey: clavePreferenciaIdioma)
        }
    }

    /**
     * Inicializa el singleton restaurando la preferencia de idioma guardada por el usuario (o Sistema por defecto).
     */
    private init() {
        let guardado = preferencias.string(forKey: clavePreferenciaIdioma) ?? IdiomaApp.sistema.rawValue
        self.idiomaSeleccionado = IdiomaApp(rawValue: guardado) ?? .sistema
    }

    /**
     * Código de idioma efectivo ("es" o "en") resolviendo la preferencia del usuario o el idioma del sistema iOS.
     *
     * @return Código ISO-639-1 activo ("es" o "en").
     */
    var codigoEfectivo: String {
        switch idiomaSeleccionado {
        case .espanol:
            return "es"
        case .ingles:
            return "en"
        case .sistema:
            let preferido = Locale.preferredLanguages.first?.lowercased() ?? "es"
            return preferido.hasPrefix("en") ? "en" : "es"
        }
    }

    /**
     * Instancia Locale activa aplicada al entorno SwiftUI y a formateadores de números, fechas y bytes.
     *
     * @return Locale correspondiente al idioma activo (`es_ES` o `en_US`).
     */
    var localeActual: Locale {
        codigoEfectivo == "en" ? Locale(identifier: "en_US") : Locale(identifier: "es_ES")
    }

    /**
     * Código de idioma en formato BCP-47 requerido por las consultas a la API v3 de TMDB.
     *
     * @return "es-ES" para español o "en-US" para inglés.
     */
    var codigoTmdb: String {
        codigoEfectivo == "en" ? "en-US" : "es-ES"
    }

    /**
     * Obtiene el Bundle localizado (`.lproj`) generado por Xcode a partir de `Localizable.xcstrings` para el idioma activo.
     *
     * @return Bundle específico del idioma seleccionado, o `Bundle.main` como respaldo.
     */
    var bundleActual: Bundle {
        if let ruta = Bundle.main.path(forResource: codigoEfectivo, ofType: "lproj"),
           let bundleLocalizado = Bundle(path: ruta) {
            return bundleLocalizado
        }
        return .main
    }

    /**
     * Devuelve el texto traducido desde `Localizable.xcstrings` para la clave indicada respetando el idioma activo.
     *
     * @param clave Clave de cadena definida en el catálogo `Localizable.xcstrings`.
     * @return Cadena localizada lista para mostrar en interfaz, alertas o notificaciones.
     */
    func texto(_ clave: String) -> String {
        bundleActual.localizedString(forKey: clave, value: nil, table: "Localizable")
    }

    /**
     * Devuelve un texto localizado con formato y soporte de plurales usando el `Locale` activo.
     *
     * @param clave Clave de cadena con especificadores de formato (por ejemplo, "%lld" o "%@").
     * @param argumentos Valores dinámicos a sustituir en la cadena traducida.
     * @return Cadena final formateada con reglas plurales y numéricas del idioma activo.
     */
    func texto(_ clave: String, _ argumentos: CVarArg...) -> String {
        let plantilla = bundleActual.localizedString(forKey: clave, value: nil, table: "Localizable")
        return String(format: plantilla, locale: localeActual, arguments: argumentos)
    }

    /**
     * Formatea una valoración decimal (0.0–10.0) usando el separador decimal propio del `Locale` activo.
     *
     * @param nota Puntuación media numérica obtenida de TMDB.
     * @return Cadena formateada (por ejemplo, "8,4" en español o "8.4" en inglés).
     */
    func formatearValoracion(_ nota: Double) -> String {
        let formateador = NumberFormatter()
        formateador.locale = localeActual
        formateador.numberStyle = .decimal
        formateador.minimumFractionDigits = 1
        formateador.maximumFractionDigits = 1
        return formateador.string(from: NSNumber(value: nota)) ?? String(format: "%.1f", nota)
    }

    /**
     * Formatea una fecha Unix en milisegundos al formato corto local del idioma activo (por ejemplo, "17 dic 2026" o "Dec 17, 2026").
     *
     * @param marcaTiempoMs Marca temporal en milisegundos desde 1970.
     * @return Fecha legible adaptada al `Locale` actual.
     */
    func formatearFecha(_ marcaTiempoMs: Int64) -> String {
        guard marcaTiempoMs > 0 else { return "" }
        let fecha = Date(timeIntervalSince1970: TimeInterval(marcaTiempoMs) / 1000.0)
        let formateador = DateFormatter()
        formateador.locale = localeActual
        formateador.dateStyle = .medium
        formateador.timeStyle = .none
        return formateador.string(from: fecha)
    }

    /**
     * Formatea un tamaño en bytes respetando el formato numérico y unidades del idioma activo.
     *
     * @param bytes Cantidad de bytes a representar.
     * @return Cadena legible (por ejemplo, "4,52 GB" en español o "4.52 GB" en inglés).
     */
    func formatearBytes(_ bytes: Int64) -> String {
        let unidad = ByteCountFormatter()
        unidad.countStyle = .file
        unidad.allowedUnits = [.useMB, .useGB, .useKB]
        unidad.includesUnit = true
        unidad.isAdaptive = true
        let crudo = unidad.string(fromByteCount: bytes)
        if codigoEfectivo == "es" {
            return crudo.replacingOccurrences(of: ".", with: ",")
        }
        return crudo.replacingOccurrences(of: ",", with: ".")
    }

    /**
     * Versión segura desde contextos no-MainActor que consulta el idioma activo guardado para construir peticiones TMDB.
     *
     * @return Código BCP-47 ("es-ES" o "en-US") para consultas remotas a TMDB.
     */
    nonisolated static func codigoTmdbActual() -> String {
        let guardado = UserDefaults.standard.string(forKey: "streamcast_idioma_app") ?? IdiomaApp.sistema.rawValue
        switch IdiomaApp(rawValue: guardado) ?? .sistema {
        case .espanol: return "es-ES"
        case .ingles: return "en-US"
        case .sistema:
            let preferido = Locale.preferredLanguages.first?.lowercased() ?? "es"
            return preferido.hasPrefix("en") ? "en-US" : "es-ES"
        }
    }

    /**
     * Traduce una cadena de forma segura desde cualquier contexto de concurrencia usando el idioma guardado.
     *
     * @param clave Clave del catálogo `Localizable.xcstrings`.
     * @return Cadena traducida en el idioma activo.
     */
    nonisolated static func textoSincrono(_ clave: String) -> String {
        let codigo = codigoTmdbActual().hasPrefix("en") ? "en" : "es"
        if let ruta = Bundle.main.path(forResource: codigo, ofType: "lproj"),
           let bundle = Bundle(path: ruta) {
            return bundle.localizedString(forKey: clave, value: nil, table: "Localizable")
        }
        return Bundle.main.localizedString(forKey: clave, value: nil, table: "Localizable")
    }

    /**
     * Traduce y formatea una cadena (incluidos plurales) desde cualquier contexto de concurrencia.
     *
     * @param clave Clave del catálogo `Localizable.xcstrings`.
     * @param argumentos Parámetros dinámicos de formato.
     * @return Cadena localizada y formateada según el idioma activo.
     */
    nonisolated static func textoSincrono(_ clave: String, _ argumentos: CVarArg...) -> String {
        let codigo = codigoTmdbActual().hasPrefix("en") ? "en" : "es"
        let locale = codigo == "en" ? Locale(identifier: "en_US") : Locale(identifier: "es_ES")
        let plantilla = textoSincrono(clave)
        return String(format: plantilla, locale: locale, arguments: argumentos)
    }
}
