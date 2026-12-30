import SwiftUI
import UIKit

/// 内存图片缓存，避免快速滑动时重复下载与内存暴涨
@MainActor
final class ImageMemoryCache {
    static let shared = ImageMemoryCache()
    private let cache = NSCache<NSURL, UIImage>()

    private init() {
        cache.countLimit = 120
        cache.totalCostLimit = 60 * 1024 * 1024 // 60 MB
    }

    func image(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func insert(_ image: UIImage, for url: URL) {
        let cost = Int(image.size.width * image.size.height * 4)
        cache.setObject(image, forKey: url as NSURL, cost: cost)
    }
}

/// 支持缓存与自动取消的异步图片视图
struct CachedAsyncImage: View {
    let url: URL
    @State private var image: UIImage?
    @State private var isFailed = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if isFailed {
                RoundedRectangle(cornerRadius: 10)
                    .fill(.quaternary)
                    .overlay {
                        Image(systemName: "book.closed")
                            .font(.largeTitle)
                            .foregroundStyle(.secondary)
                    }
            } else {
                RoundedRectangle(cornerRadius: 10)
                    .fill(.quaternary)
                    .overlay {
                        ProgressView()
                    }
            }
        }
        .task(id: url) {
            await loadImage()
        }
    }

    private func loadImage() async {
        if let cached = ImageMemoryCache.shared.image(for: url) {
            self.image = cached
            return
        }

        self.image = nil
        self.isFailed = false

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            try Task.checkCancellation()
            if let uiImage = UIImage(data: data) {
                ImageMemoryCache.shared.insert(uiImage, for: url)
                self.image = uiImage
            } else {
                self.isFailed = true
            }
        } catch is CancellationError {
            // 快速滑动滑出屏幕时静默取消，不标记失败
        } catch {
            self.isFailed = true
        }
    }
}
