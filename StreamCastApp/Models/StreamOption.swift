import Foundation

struct StreamOption: Identifiable, Codable, Hashable {
    var id: String { "\(serverName)-\(videoUrl)-\(infoHash)" }
    let serverName: String
    let description: String
    let quality: String
    let videoUrl: String
    var isRealDebrid: Bool = false
    var addonName: String = ""
    var languageBadge: String = ""
    var fileSize: String = ""
    var infoHash: String = ""
}
