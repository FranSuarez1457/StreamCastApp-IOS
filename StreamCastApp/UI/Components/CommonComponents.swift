import SwiftUI

struct MediaPosterItem: View {
    let item: MediaItem
    var width: CGFloat = 120
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 6) {
                ZStack(alignment: .topTrailing) {
                    AsyncImage(url: URL(string: item.posterUrl ?? "")) { phase in
                        switch phase {
                        case .success(let image):
                            image
                                .resizable()
                                .scaledToFill()
                        case .failure:
                            Rectangle()
                                .fill(Color.darkCard)
                                .overlay(
                                    Image(systemName: "film")
                                        .foregroundStyle(Color.textSecondary)
                                )
                        default:
                            Rectangle()
                                .fill(Color.darkCard)
                                .overlay(ProgressView().tint(.primaryAccent))
                        }
                    }
                    .frame(width: width, height: width * 1.5)
                    .clipped()
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .allowsHitTesting(false)

                    if let rating = item.rating, !rating.isEmpty {
                        Text("★ \(rating)")
                            .font(.caption2.bold())
                            .foregroundStyle(Color.goldYellow)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.75))
                            .clipShape(Capsule())
                            .padding(6)
                    }
                }

                Text(item.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Color.textPrimary)
                    .lineLimit(1)
                    .frame(width: width, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct MediaHorizontalRow: View {
    let title: String
    let items: [MediaItem]
    let onItemClick: (MediaItem) -> Void

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(title)
                    .font(.headline.bold())
                    .foregroundStyle(Color.textPrimary)
                    .padding(.horizontal, 16)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(items, id: \.uniqueIdentityKey) { item in
                            MediaPosterItem(item: item) {
                                onItemClick(item)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
    }
}

struct PlatformItemView: View {
    let platform: Platform
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            ZStack {
                Image(platform.assetName)
                    .resizable()
                    .scaledToFit()
                    .padding(10)
            }
            .frame(width: 110, height: 65)
            .amethystCard(cornerRadius: 12)
        }
        .buttonStyle(.plain)
    }
}

struct OfflineStateView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 46))
                .foregroundStyle(Color.primaryAccentGlow)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Color.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Button(action: onRetry) {
                Text("Reintentar conexión")
                    .font(.subheadline.bold())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Color.primaryAccent)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct HeroBannerView: View {
    let items: [MediaItem]
    var badgeText: String? = "TENDENCIAS HOY"
    let onItemClick: (MediaItem) -> Void

    @State private var currentIndex = 0
    private let timer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    var body: some View {
        if !items.isEmpty {
            GeometryReader { geo in
                TabView(selection: $currentIndex) {
                    ForEach(Array(items.enumerated()), id: \.element.uniqueIdentityKey) { index, item in
                        ZStack(alignment: .bottomLeading) {
                            AsyncImage(url: URL(string: item.backdropUrl ?? item.posterUrl ?? "")) { phase in
                                switch phase {
                                case .success(let image):
                                    image
                                        .resizable()
                                        .scaledToFill()
                                default:
                                    Rectangle().fill(Color.darkCard)
                                }
                            }
                            .frame(width: geo.size.width, height: 320)
                            .clipped()

                            LinearGradient(
                                colors: [.clear, Color.darkBackground.opacity(0.65), Color.darkBackground],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(width: geo.size.width, height: 320)

                            VStack(alignment: .leading, spacing: 6) {
                                if let badgeText {
                                    Text(badgeText)
                                        .font(.caption2.bold())
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Color.secondaryAccent)
                                        .clipShape(Capsule())
                                }
                                Text(item.title)
                                    .font(.title2.bold())
                                    .foregroundStyle(Color.textPrimary)
                                    .lineLimit(2)

                                HStack(spacing: 10) {
                                    if let year = item.year {
                                        Text(year).font(.caption).foregroundStyle(Color.textSecondary)
                                    }
                                    if let rating = item.rating {
                                        Text("★ \(rating)").font(.caption.bold()).foregroundStyle(Color.goldYellow)
                                    }
                                    if let info = item.info {
                                        Text(info).font(.caption).foregroundStyle(Color.textSecondary).lineLimit(1)
                                    }
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 38)
                            .frame(width: geo.size.width, alignment: .leading)
                        }
                        .frame(width: geo.size.width, height: 320)
                        .clipped()
                        .contentShape(Rectangle())
                        .onTapGesture { onItemClick(item) }
                        .tag(index)
                    }
                }
                .frame(width: geo.size.width, height: 320)
                .tabViewStyle(.page(indexDisplayMode: .automatic))
            }
            .frame(height: 320)
            .onReceive(timer) { _ in
                guard items.count > 1 else { return }
                withAnimation {
                    currentIndex = (currentIndex + 1) % items.count
                }
            }
        }
    }
}

struct EpisodeRowItemView: View {
    let episode: Episode
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ZStack(alignment: .bottomTrailing) {
                    AsyncImage(url: URL(string: episode.imageUrl ?? "")) { phase in
                        switch phase {
                        case .success(let img):
                            img.resizable().scaledToFill()
                        default:
                            Rectangle()
                                .fill(Color.darkCardElevated)
                                .overlay(Image(systemName: "play.rectangle").foregroundStyle(Color.textSecondary))
                        }
                    }
                    .frame(width: 140, height: 80)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    if let dur = episode.duration {
                        Text(dur)
                            .font(.caption2.bold())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.black.opacity(0.75))
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .padding(4)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("\(episode.episodeNumber). \(episode.title)")
                        .font(.subheadline.bold())
                        .foregroundStyle(Color.textPrimary)
                        .lineLimit(2)

                    if let syn = episode.synopsis, !syn.isEmpty {
                        Text(syn)
                            .font(.caption)
                            .foregroundStyle(Color.textSecondary)
                            .lineLimit(3)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .amethystCard(cornerRadius: 12)
        }
        .buttonStyle(.plain)
    }
}
