import SwiftUI

struct Platform: Identifiable, Hashable {
    let id: String
    let name: String
    let accentHex: UInt
    let shortCode: String

    var providerId: Int { Int(id) ?? 0 }

    static let allPlatforms: [Platform] = [
        Platform(id: "8", name: "Netflix", accentHex: 0xE50914, shortCode: "N"),
        Platform(id: "1899", name: "Max", accentHex: 0x002BE7, shortCode: "MAX"),
        Platform(id: "119", name: "Prime Video", accentHex: 0x00A8E1, shortCode: "PRIME"),
        Platform(id: "337", name: "Disney+", accentHex: 0x113CCF, shortCode: "D+"),
        Platform(id: "350", name: "Apple TV+", accentHex: 0xA2AAAD, shortCode: "ATV+"),
        Platform(id: "1773", name: "SkyShowtime", accentHex: 0x7A28CB, shortCode: "SKY"),
        Platform(id: "149", name: "Movistar+", accentHex: 0x019DF4, shortCode: "M+"),
        Platform(id: "63", name: "Filmin", accentHex: 0x00D084, shortCode: "FILMIN")
    ]
}
