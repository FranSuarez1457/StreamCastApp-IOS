import Foundation

struct MediaItem: Identifiable, Codable, Hashable {
    var id: String
    var title: String
    var type: String // "movie" o "serie"
    var posterUrl: String?
    var backdropUrl: String?
    var year: String?
    var rating: String?
    var info: String?
    var synopsis: String?
    var link: String?
    var cast: [String]?
    var platform: String?

    var isMovie: Bool {
        type.lowercased() == "movie"
    }

    var isSeries: Bool {
        type.lowercased() == "serie" || type.lowercased() == "tv"
    }

    var tmdbId: Int? {
        Int(id)
    }

    init(
        id: String = UUID().uuidString,
        title: String = "",
        type: String = "movie",
        posterUrl: String? = nil,
        backdropUrl: String? = nil,
        year: String? = nil,
        rating: String? = nil,
        info: String? = nil,
        synopsis: String? = nil,
        link: String? = nil,
        cast: [String]? = nil,
        platform: String? = nil
    ) {
        self.id = id
        self.title = title
        self.type = type
        self.posterUrl = posterUrl
        self.backdropUrl = backdropUrl
        self.year = year
        self.rating = rating
        self.info = info
        self.synopsis = synopsis
        self.link = link
        self.cast = cast
        self.platform = platform
    }
}
