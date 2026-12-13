import SwiftUI

struct ContinueWatchingRow: View {
    let items: [LocalMediaEntity]
    let onResume: (LocalMediaEntity) -> Void
    let onRemove: (LocalMediaEntity) -> Void

    var body: some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("Continuar viendo")
                    .font(.headline.bold())
                    .foregroundStyle(Color.textPrimary)
                    .padding(.horizontal, 16)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(items) { entity in
                            ContinueWatchingCard(
                                entity: entity,
                                onTap: { onResume(entity) },
                                onRemove: { onRemove(entity) }
                            )
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
    }
}

private struct ContinueWatchingCard: View {
    let entity: LocalMediaEntity
    let onTap: () -> Void
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                Button(action: onTap) {
                    ZStack(alignment: .bottom) {
                        AsyncImage(url: URL(string: entity.posterUrl ?? "")) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().scaledToFill()
                            default:
                                Rectangle().fill(Color.darkCard)
                            }
                        }
                        .frame(width: 185, height: 105)
                        .clipped()

                        Color.black.opacity(0.3)

                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(.white.opacity(0.92))
                            .frame(maxHeight: .infinity)

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Rectangle().fill(Color.white.opacity(0.25))
                                Rectangle()
                                    .fill(Color.primaryAccentBright)
                                    .frame(width: geo.size.width * entity.progressFraction)
                            }
                        }
                        .frame(height: 4)
                    }
                    .frame(width: 185, height: 105)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)

                Button(action: onRemove) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.white, Color.black.opacity(0.75))
                }
                .padding(6)
            }

            Text(entity.title ?? "Sin título")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color.textPrimary)
                .lineLimit(1)
                .frame(width: 185, alignment: .leading)

            if !entity.remainingMinutesText.isEmpty {
                Text(entity.remainingMinutesText)
                    .font(.caption2)
                    .foregroundStyle(Color.textSecondary)
            }
        }
    }
}
