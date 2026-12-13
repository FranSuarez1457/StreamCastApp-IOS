import Foundation

final class StreamResolverClient {
    static let shared = StreamResolverClient()

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 10
        return URLSession(configuration: config)
    }()

    private init() {}

    func getDemoStreams() -> [StreamOption] {
        [
            StreamOption(
                serverName: "Stream HLS Demo (Big Buck Bunny)",
                description: "Stream HLS adaptable de prueba (Mux)",
                quality: "1080p",
                videoUrl: "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8",
                addonName: "Demo",
                languageBadge: "Inglés / V.O."
            ),
            StreamOption(
                serverName: "MP4 Directo Demo (For Bigger Blazes)",
                description: "MP4 directo HD (Google Storage)",
                quality: "720p",
                videoUrl: "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4",
                addonName: "Demo",
                languageBadge: "Inglés / V.O."
            ),
            StreamOption(
                serverName: "Stream HLS Demo (Sintel)",
                description: "Corto animado en HLS",
                quality: "1080p",
                videoUrl: "https://bitdash-a.akamaihd.net/content/sintel/hls/playlist.m3u8",
                addonName: "Demo",
                languageBadge: "Inglés / V.O."
            )
        ]
    }

    func fetchStreams(
        imdbId: String?,
        tmdbId: Int?,
        isSeries: Bool,
        season: Int = 1,
        episode: Int = 1,
        realDebridKey: String?
    ) async -> [StreamOption] {
        var collected: [StreamOption] = []

        // 1. Streams personalizados en Supabase
        if let custom = try? await SupabaseClient.shared.getCustomStreams(
            imdbId: imdbId,
            tmdbId: tmdbId,
            mediaType: isSeries ? "serie" : "movie",
            season: isSeries ? season : nil,
            episode: isSeries ? episode : nil
        ) {
            for item in custom {
                collected.append(
                    StreamOption(
                        serverName: item.serverName,
                        description: item.title.isEmpty ? "Servidor privado StreamCast" : item.title,
                        quality: item.quality,
                        videoUrl: item.streamUrl,
                        isRealDebrid: false,
                        addonName: "Servidor Propio",
                        languageBadge: item.language
                    )
                )
            }
        }

        guard let imdbId, imdbId.hasPrefix("tt") else {
            return collected.isEmpty ? getDemoStreams() : collected
        }

        let mediaSegment = isSeries ? "series/\(imdbId):\(season):\(episode).json" : "movie/\(imdbId).json"
        let rdKey = realDebridKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        var queries: [(addon: String, url: String, isRd: Bool)] = []
        if !rdKey.isEmpty {
            queries.append(("Peerflix", "https://addon.peerflix.mov/language=es%7Crealdebrid=\(rdKey)/stream/\(mediaSegment)", true))
            queries.append(("Torrentio", "https://torrentio.strem.fun/sort=qualitysize%7Clanguage=spanish%7Crealdebrid=\(rdKey)/stream/\(mediaSegment)", true))
        }
        queries.append(("Peerflix", "https://addon.peerflix.mov/stream/\(mediaSegment)", false))
        queries.append(("Torrentio", "https://torrentio.strem.fun/sort=qualitysize%7Clanguage=spanish/stream/\(mediaSegment)", false))
        queries.append(("Comet", "https://comet.elfhosted.com/stream/\(mediaSegment)", false))
        queries.append(("MediaFusion", "https://mediafusion.elfhosted.com/stream/\(mediaSegment)", false))

        let addonResults = await withTaskGroup(of: [StreamOption].self) { group in
            for q in queries {
                group.addTask { [weak self] in
                    guard let self else { return [] }
                    return await self.queryStremioAddon(addonName: q.addon, urlString: q.url, isRdSource: q.isRd)
                }
            }
            var all: [StreamOption] = []
            for await batch in group {
                all.append(contentsOf: batch)
            }
            return all
        }

        collected.append(contentsOf: addonResults)

        if collected.isEmpty {
            return getDemoStreams()
        }

        return collected.sorted { a, b in
            scoreStream(a) > scoreStream(b)
        }
    }

    private func queryStremioAddon(addonName: String, urlString: String, isRdSource: Bool) async -> [StreamOption] {
        guard let url = URL(string: urlString) else { return [] }
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let streams = json["streams"] as? [[String: Any]] else {
                return []
            }

            return streams.compactMap { item -> StreamOption? in
                let rawTitle = (item["title"] as? String) ?? (item["description"] as? String) ?? ""
                let rawName = (item["name"] as? String) ?? addonName
                let directUrl = item["url"] as? String ?? ""
                let infoHash = item["infoHash"] as? String ?? extractInfoHash(from: directUrl)

                let finalUrl = !directUrl.isEmpty ? directUrl : (infoHash.isEmpty ? "" : "magnet:?xt=urn:btih:\(infoHash)")
                guard !finalUrl.isEmpty else { return nil }

                let combined = "\(rawName) \(rawTitle)"
                let quality = detectQuality(combined)
                let lang = detectLanguage(combined)
                let size = extractFileSize(rawTitle)
                let isRd = isRdSource || combined.lowercased().contains("[rd") || combined.lowercased().contains("realdebrid")

                return StreamOption(
                    serverName: rawName.replacingOccurrences(of: "\n", with: " "),
                    description: rawTitle.replacingOccurrences(of: "\n", with: " • "),
                    quality: quality,
                    videoUrl: finalUrl,
                    isRealDebrid: isRd,
                    addonName: addonName,
                    languageBadge: lang,
                    fileSize: size,
                    infoHash: infoHash
                )
            }
        } catch {
            return []
        }
    }

    // MARK: - Real-Debrid
    func resolveTorrentViaRealDebrid(infoHash: String, apiKey: String) async throws -> String {
        let cleanKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanKey.isEmpty else {
            throw NSError(domain: "RealDebrid", code: 401, userInfo: [NSLocalizedDescriptionKey: "Configura tu API Key de Real-Debrid en el Perfil."])
        }

        // 1. addMagnet
        let magnet = "magnet:?xt=urn:btih:\(infoHash)"
        var addReq = URLRequest(url: URL(string: "https://api.real-debrid.com/rest/1.0/torrents/addMagnet")!)
        addReq.httpMethod = "POST"
        addReq.setValue("Bearer \(cleanKey)", forHTTPHeaderField: "Authorization")
        addReq.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        addReq.httpBody = "magnet=\(magnet.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? magnet)".data(using: .utf8)

        let (addData, _) = try await session.data(for: addReq)
        guard let addJson = try JSONSerialization.jsonObject(with: addData) as? [String: Any],
              let torrentId = addJson["id"] as? String else {
            throw NSError(domain: "RealDebrid", code: 500, userInfo: [NSLocalizedDescriptionKey: "Error añadiendo magnet a Real-Debrid."])
        }

        // 2. selectFiles
        var selReq = URLRequest(url: URL(string: "https://api.real-debrid.com/rest/1.0/torrents/selectFiles/\(torrentId)")!)
        selReq.httpMethod = "POST"
        selReq.setValue("Bearer \(cleanKey)", forHTTPHeaderField: "Authorization")
        selReq.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        selReq.httpBody = "files=all".data(using: .utf8)
        _ = try await session.data(for: selReq)

        // 3. info
        var infoReq = URLRequest(url: URL(string: "https://api.real-debrid.com/rest/1.0/torrents/info/\(torrentId)")!)
        infoReq.setValue("Bearer \(cleanKey)", forHTTPHeaderField: "Authorization")
        let (infoData, _) = try await session.data(for: infoReq)
        guard let infoJson = try JSONSerialization.jsonObject(with: infoData) as? [String: Any],
              let links = infoJson["links"] as? [String],
              let firstLink = links.first else {
            throw NSError(domain: "RealDebrid", code: 404, userInfo: [NSLocalizedDescriptionKey: "El torrent no está cacheado en Real-Debrid."])
        }

        // 4. unrestrict/link
        var unReq = URLRequest(url: URL(string: "https://api.real-debrid.com/rest/1.0/unrestrict/link")!)
        unReq.httpMethod = "POST"
        unReq.setValue("Bearer \(cleanKey)", forHTTPHeaderField: "Authorization")
        unReq.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        unReq.httpBody = "link=\(firstLink.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? firstLink)".data(using: .utf8)

        let (unData, _) = try await session.data(for: unReq)
        guard let unJson = try JSONSerialization.jsonObject(with: unData) as? [String: Any],
              let downloadUrl = unJson["download"] as? String else {
            throw NSError(domain: "RealDebrid", code: 500, userInfo: [NSLocalizedDescriptionKey: "No se pudo obtener enlace directo."])
        }

        return downloadUrl
    }

    // MARK: - Helpers de Parseo y Scoring
    private func extractInfoHash(from url: String) -> String {
        let lower = url.lowercased()
        guard let range = lower.range(of: "btih:") else { return "" }
        let suffix = lower[range.upperBound...]
        return String(suffix.prefix(while: { $0.isLetter || $0.isNumber }))
    }

    private func detectQuality(_ text: String) -> String {
        let upper = text.uppercased()
        var q = "HD"
        if upper.contains("2160P") || upper.contains("4K") || upper.contains("UHD") {
            q = "4K"
        } else if upper.contains("1080P") {
            q = "1080p"
        } else if upper.contains("720P") {
            q = "720p"
        } else if upper.contains("480P") {
            q = "480p"
        }
        if upper.contains("DV") || upper.contains("DOLBY VISION") {
            q += " DV"
        } else if upper.contains("HDR") {
            q += " HDR"
        }
        return q
    }

    private func detectLanguage(_ text: String) -> String {
        let lower = text.lowercased()
        let hasEs = lower.contains("castellano") || lower.contains("español") || lower.contains("spanish") || lower.contains("🇪🇸") || lower.contains("esp")
        let hasLat = lower.contains("latino") || lower.contains("🇲🇽")
        let hasEng = lower.contains("english") || lower.contains("eng") || lower.contains("🇬🇧") || lower.contains("🇺🇸")
        let hasSub = lower.contains("vose") || lower.contains("sub")

        if hasEs && hasEng { return "Dual (ESP / ENG)" }
        if hasEs { return "Castellano" }
        if hasLat { return "Latino" }
        if hasSub { return "VOSE (Subtitulado)" }
        return "Inglés / V.O."
    }

    private func extractFileSize(_ text: String) -> String {
        let pattern = #"(\d+(?:[.,]\d+)?\s*(?:GB|MB))"#
        if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
           let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
           let range = Range(match.range(at: 1), in: text) {
            return String(text[range])
        }
        return ""
    }

    private func scoreStream(_ stream: StreamOption) -> Int {
        var score = 0
        if stream.addonName == "Servidor Propio" { score += 5000 }
        if stream.isRealDebrid { score += 2000 }
        if stream.languageBadge.contains("Castellano") || stream.languageBadge.contains("Dual") { score += 1000 }
        if stream.languageBadge.contains("Latino") { score += 600 }
        if stream.addonName == "Peerflix" { score += 300 }
        if stream.quality.contains("4K") { score += 200 }
        else if stream.quality.contains("1080p") { score += 150 }
        else if stream.quality.contains("720p") { score += 100 }
        return score
    }
}
