import Foundation
import Security

/// Almacén cifrado nativo de iOS (Keychain) para guardar tokens JWT y claves API sin exponerlos en texto plano.
final class AlmacenKeychain {
    static let compartido = AlmacenKeychain()

    private let servicio = "com.streamcastapp.keychain"

    /**
     * Inicializador privado para garantizar el patrón singleton en AlmacenKeychain.
     */
    private init() {}

    /**
     * Guarda o actualiza de forma cifrada una cadena secreta en el Keychain de iOS.
     *
     * @param valor Secreto a almacenar (si está vacío se elimina la entrada existente).
     * @param clave Identificador lógico de la cuenta/clave dentro del Keychain.
     * @return true si la operación se completó correctamente; false si ocurrió un error de Security.
     */
    @discardableResult
    func guardar(_ valor: String, clave: String) -> Bool {
        guard !valor.isEmpty else {
            return eliminar(clave: clave)
        }
        guard let datos = valor.data(using: .utf8) else { return false }

        let consultaBusqueda: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servicio,
            kSecAttrAccount as String: clave
        ]

        let atributosActualizacion: [String: Any] = [
            kSecValueData as String: datos,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock
        ]

        let estadoActualizacion = SecItemUpdate(consultaBusqueda as CFDictionary, atributosActualizacion as CFDictionary)
        if estadoActualizacion == errSecSuccess {
            return true
        }
        if estadoActualizacion == errSecItemNotFound {
            var consultaAlta = consultaBusqueda
            consultaAlta[kSecValueData as String] = datos
            consultaAlta[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            return SecItemAdd(consultaAlta as CFDictionary, nil) == errSecSuccess
        }
        return false
    }

    /**
     * Recupera de forma segura una cadena secreta almacenada previamente en el Keychain de iOS.
     *
     * @param clave Identificador lógico de la clave a leer.
     * @return Cadena descifrada o nil si no existe en el Keychain.
     */
    func leer(clave: String) -> String? {
        let consulta: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servicio,
            kSecAttrAccount as String: clave,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var resultado: AnyObject?
        let estado = SecItemCopyMatching(consulta as CFDictionary, &resultado)
        guard estado == errSecSuccess,
              let datos = resultado as? Data,
              let cadena = String(data: datos, encoding: .utf8) else {
            return nil
        }
        return cadena
    }

    /**
     * Elimina de forma permanente una entrada secreta del Keychain de iOS.
     *
     * @param clave Identificador lógico de la entrada a borrar.
     * @return true si se borró o no existía; false si falló la operación.
     */
    @discardableResult
    func eliminar(clave: String) -> Bool {
        let consulta: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: servicio,
            kSecAttrAccount as String: clave
        ]
        let estado = SecItemDelete(consulta as CFDictionary)
        return estado == errSecSuccess || estado == errSecItemNotFound
    }
}
