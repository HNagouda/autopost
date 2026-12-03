import AutopostCore
import SwiftUI

// Profile grid tiles have been 3:4 since 2025, so a 4:5 post loses a little off each side there.
private let gridTileRatio = 3.0 / 4.0

/// The selected post first, then the others, the way a follower scrolls into it.
struct FeedScreen: View {
    let handle: String

    @Environment(LibraryStore.self) private var store
    @State private var directionLock = ScrollDirectionLock()

    var body: some View {
        let posts = store.selectedPost.map { selected in [selected] + store.library.posts.filter { $0.id != selected.id } } ?? []

        VStack(spacing: 0) {
            HStack {
                Text("Home").font(.system(size: 24, weight: .bold))
                Spacer()
                Image(systemName: "heart")
                Image(systemName: "paperplane").padding(.leading, 18)
            }
            .font(.system(size: 22))
            .padding(.horizontal, 16)
            .frame(height: 44)

            ScrollView {
                LazyVStack(spacing: 18) {
                    ForEach(posts.filter { !$0.photos.isEmpty }) { post in
                        FeedPost(post: post, handle: handle)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
        .onAppear { directionLock.start() }
        .onDisappear { directionLock.stop() }
    }
}

private struct FeedPost: View {
    let post: Post
    let handle: String

    @Environment(LibraryStore.self) private var store
    @Environment(ThumbnailStore.self) private var thumbnails
    @State private var slide: Int? = 0

    private var slides: [Slide] { post.slides }

    var body: some View {
        let width = PhonePreviewView.screenSize.width
        // Every slide is cropped to the first one's shape.
        let first = post.photos[0]
        let firstRatio = FramedPhotoView.canvasRatio(
            photo: first, frame: post.frame(for: first), thumbnails: FramedPhotoView.loadedThumbnails(for: first, in: thumbnails),
            cameraNames: store.library.cameraNames
        ) / Double(first.slideCount)
        let ratio = min(max(firstRatio, InstagramFeed.tallestRatio), InstagramFeed.widestRatio)

        VStack(alignment: .leading, spacing: 0) {
            header
            carousel(width: width, ratio: ratio)
            actions
            VStack(alignment: .leading, spacing: 4) {
                Text("Liked by a friend and others").font(.system(size: 13, weight: .semibold))
                (Text(handle).bold() + Text("  \(post.name)"))
                    .font(.system(size: 13))
                Text("Just now").font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Avatar(size: 32)
            Text(handle).font(.system(size: 13, weight: .semibold))
            Spacer()
            Image(systemName: "ellipsis")
        }
        .padding(.horizontal, 12)
        .frame(height: 52)
    }

    private func carousel(width: Double, ratio: Double) -> some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                // Identified by position, because the scroll position and the dots count slides.
                ForEach(slides.indices, id: \.self) { index in
                    FilledFramedPhoto(photo: slides[index].photo, slide: slides[index].index, frame: post.frame, width: width, ratio: ratio, post: post, slideNumber: index)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $slide)
        .scrollIndicators(.hidden)
        .frame(width: width, height: width / ratio)
        .overlay(alignment: .topTrailing) {
            if slides.count > 1 {
                Text("\((slide ?? 0) + 1)/\(slides.count)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(.black.opacity(0.6), in: Capsule())
                    .padding(12)
            }
        }
        .overlay { pagingArrows }
    }

    /// A mouse cannot swipe, so arrows page the carousel like the web version.
    private var pagingArrows: some View {
        HStack {
            if (slide ?? 0) > 0 {
                arrow("chevron.left") { slide = (slide ?? 0) - 1 }
            }
            Spacer()
            if (slide ?? 0) < slides.count - 1 {
                arrow("chevron.right") { slide = (slide ?? 0) + 1 }
            }
        }
        .padding(.horizontal, 10)
    }

    private func arrow(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            withAnimation(.easeOut(duration: 0.25)) { action() }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.black)
                .frame(width: 26, height: 26)
                .background(.white.opacity(0.85), in: Circle())
        }
        .buttonStyle(.plain)
    }

    private var actions: some View {
        HStack(spacing: 16) {
            Image(systemName: "heart")
            Image(systemName: "bubble.right")
            Image(systemName: "paperplane")
            Spacer()
            Image(systemName: "bookmark")
        }
        .font(.system(size: 22))
        .padding(.horizontal, 14)
        .frame(height: 46)
        .overlay {
            if slides.count > 1 {
                HStack(spacing: 4) {
                    ForEach(0..<slides.count, id: \.self) { index in
                        Circle()
                            .fill(index == (slide ?? 0) ? Color.accentColor : Color.secondary.opacity(0.4))
                            .frame(width: 6, height: 6)
                    }
                }
            }
        }
    }
}

/// The profile grid, newest post first, so the last post in the sidebar lands top left.
/// With Instagram connected, the planned posts sit on top of the account's real ones, as they will after posting.
struct ProfileScreen: View {
    let handle: String

    @Environment(LibraryStore.self) private var store
    @Environment(InstagramAccount.self) private var instagram

    var body: some View {
        let posts = store.library.posts.reversed().filter { !$0.photos.isEmpty }
        let profile = instagram.profile

        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(handle).font(.system(size: 22, weight: .bold))
                    Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Image(systemName: "line.3.horizontal").font(.system(size: 22))
                }
                HStack(spacing: 28) {
                    Avatar(size: 86)
                    stat("\(posts.count + (profile?.mediaCount ?? 0))", "posts")
                    stat(profile?.followersCount.formatted() ?? "1,204", "followers")
                    stat(profile?.followsCount.formatted() ?? "388", "following")
                }
                if let profile {
                    // The API does not hand out the bio, so a connected profile shows only the name.
                    if let name = profile.name, !name.isEmpty {
                        Text(name).font(.system(size: 13, weight: .semibold))
                    }
                } else {
                    Text("Photos on film and digital").font(.system(size: 13))
                }
                HStack(spacing: 6) {
                    profileButton("Edit profile")
                    profileButton("Share profile")
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)

            HStack {
                Image(systemName: "square.grid.3x3.fill").frame(maxWidth: .infinity)
                Image(systemName: "play.rectangle").frame(maxWidth: .infinity).foregroundStyle(.secondary)
                Image(systemName: "person.crop.square").frame(maxWidth: .infinity).foregroundStyle(.secondary)
            }
            .font(.system(size: 20))
            .frame(height: 40)

            grid(posts)
        }
        .scrollIndicators(.hidden)
    }

    private func grid(_ posts: [Post]) -> some View {
        let spacing = 2.0
        let tileWidth = (PhonePreviewView.screenSize.width - 2 * spacing) / 3
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(tileWidth), spacing: spacing), count: 3), spacing: spacing) {
            ForEach(posts) { post in
                FilledFramedPhoto(photo: post.photos[0], frame: post.frame, width: tileWidth, ratio: gridTileRatio, post: post, slideNumber: 0, isGridTile: true)
                    .overlay(alignment: .topTrailing) {
                        if post.slides.count > 1 {
                            TileBadge(symbol: carouselSymbol)
                        }
                    }
                    .overlay {
                        if post.id == store.selectedPostID {
                            Rectangle().strokeBorder(Color.accentColor, lineWidth: 2)
                        }
                    }
            }
            ForEach(instagram.media) { media in
                PublishedTile(media: media, width: tileWidth)
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 0) {
            Text(value).font(.system(size: 16, weight: .semibold))
            Text(label).font(.system(size: 13))
        }
    }

    private func profileButton(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
    }
}

/// One slide of a framed photo cropped to fill a box of `ratio`, centred, the way the app crops feed slides and grid
/// tiles. A panorama is drawn whole and slid along, so its slides meet exactly at the seams.
struct FilledFramedPhoto: View {
    let photo: Photo
    var slide = 0
    let frame: FrameSettings
    let width: Double
    let ratio: Double
    // The post and which of its slides this is, so the compressed version of the exported slide can be shown instead.
    var post: Post?
    var slideNumber = 0
    var isGridTile = false

    @Environment(LibraryStore.self) private var store
    @Environment(ThumbnailStore.self) private var thumbnails
    @AppStorage(PhonePreviewView.compressionKey) private var compression = CompressionLevel.off.rawValue

    var body: some View {
        let slideRatio = FramedPhotoView.canvasRatio(
            photo: photo, frame: frame.applying(photo.adjustments), thumbnails: FramedPhotoView.loadedThumbnails(for: photo, in: thumbnails),
            cameraNames: store.library.cameraNames
        ) / Double(photo.slideCount)
        let height = width / ratio
        let size = slideRatio > ratio
            ? CGSize(width: height * slideRatio, height: height)
            : CGSize(width: width, height: width / slideRatio)

        FramedPhotoView(photo: photo, frame: frame)
            .frame(width: size.width * Double(photo.slideCount), height: size.height)
            .offset(x: (width - size.width) / 2 - size.width * Double(slide))
            .frame(width: width, height: height, alignment: .leading)
            .clipped()
            .overlay {
                if let post, let level = CompressionLevel(rawValue: compression), level != .off {
                    CompressedSlide(post: post, slideNumber: slideNumber, level: level, isGridTile: isGridTile)
                }
            }
    }
}

/// The slide as exported, scaled to 1080 px and compressed again, drawn over the live preview once it is ready.
/// Rendering the slides takes a moment, and again after every edit, so it waits for the edits to stop first.
private struct CompressedSlide: View {
    let post: Post
    let slideNumber: Int
    let level: CompressionLevel
    let isGridTile: Bool

    @Environment(LibraryStore.self) private var store
    @Environment(SlidePreviewCache.self) private var cache
    @State private var image: CGImage?

    private struct Key: Equatable {
        var post: Post
        var slideNumber: Int
        var level: CompressionLevel
        var export: ExportSettings
        var cameraNames: [String: String]
    }

    var body: some View {
        GeometryReader { geometry in
            if let image {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
            }
        }
        .allowsHitTesting(false)
        .task(id: Key(post: post, slideNumber: slideNumber, level: level, export: store.library.export, cameraNames: store.library.cameraNames)) {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            guard let urls = try? await cache.slideURLs(
                for: post, settings: store.library.export, cameraNames: store.library.cameraNames, firstPhotoOnly: isGridTile
            ), urls.indices.contains(slideNumber) else { return }
            let url = urls[slideNumber]
            let level = level
            let data = await Task.detached { InstagramCompression.data(forFileAt: url, level: level) }.value
            guard !Task.isCancelled, let data, let decoded = InstagramCompression.decode(data) else { return }
            image = decoded
        }
    }
}

private let carouselSymbol = "square.on.square.fill"
private let videoSymbol = "play.fill"

/// A post already on Instagram, cropped to the grid tile like the planned ones.
private struct PublishedTile: View {
    let media: InstagramMedia
    let width: Double

    var body: some View {
        AsyncImage(url: media.tileImageURL) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Rectangle().fill(.quaternary)
        }
        .frame(width: width, height: width / gridTileRatio)
        .clipped()
        .overlay(alignment: .topTrailing) {
            if media.isCarousel {
                TileBadge(symbol: carouselSymbol)
            } else if media.isVideo {
                TileBadge(symbol: videoSymbol)
            }
        }
    }
}

private struct TileBadge: View {
    let symbol: String

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 13))
            .foregroundStyle(.white)
            .shadow(radius: 2)
            .padding(6)
    }
}

/// The connected account's profile picture, or a placeholder person, inside the story ring.
private struct Avatar: View {
    let size: Double

    @Environment(InstagramAccount.self) private var instagram

    var body: some View {
        Circle()
            .fill(.quaternary)
            .overlay {
                if let url = instagram.profile?.profilePictureURL {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        placeholder
                    }
                    .clipShape(Circle())
                } else {
                    placeholder
                }
            }
            .padding(size * 0.06)
            .overlay {
                Circle().strokeBorder(
                    AngularGradient(colors: [.orange, .pink, .purple, .orange], center: .center),
                    lineWidth: size * 0.05
                )
            }
            .frame(width: size, height: size)
    }

    private var placeholder: some View {
        Image(systemName: "person.fill").font(.system(size: size * 0.45)).foregroundStyle(.secondary)
    }
}
