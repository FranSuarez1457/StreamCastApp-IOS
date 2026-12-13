import Foundation

struct Episode: Identifiable, Codable, Hashable {
    var id: String
    var seriesId: String
    var seasonNumber: Int
    var episodeNumber: Int
    var title: String
    var duration: String?
    var imageUrl: String?
    var synopsis: String?

    init(
        id: String = UUID().uuidString,
        seriesId: String = "",
        seasonNumber: Int = 1,
        episodeNumber: Int = 1,
        title: String = "",
        duration: String? = nil,
        imageUrl: String? = nil,
        synopsis: String? = nil
    ) {
        self.id = id
        self.seriesId = seriesId
        self.seasonNumber = seasonNumber
        self.episodeNumber = episodeNumber
        self.title = title
        self.duration = duration
        self.imageUrl = imageUrl
        self.synopsis = synopsis
    }
}
