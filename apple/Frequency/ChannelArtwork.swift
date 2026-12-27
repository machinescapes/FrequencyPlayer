import Foundation
import ImageIO

actor ChannelArtwork {
    static let shared = ChannelArtwork()

    private final class Frame: NSObject {
        let image: CGImage
        init(_ image: CGImage) { self.image = image }
    }

    private let images = NSCache<NSURL, Frame>()

    init() {
        images.countLimit = 160
        images.totalCostLimit = 12 * 1024 * 1024
    }

    func load(_ url: URL) async -> CGImage? {
        if let saved = images.object(forKey: url as NSURL) { return saved.image }
        guard let (file, response) = try? await URLSession.shared.download(from: url) else { return nil }
        defer { try? FileManager.default.removeItem(at: file) }
        guard !Task.isCancelled, let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 4_000_000,
              let source = CGImageSourceCreateWithURL(file as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 144
              ] as CFDictionary) else { return nil }
        images.setObject(Frame(image), forKey: url as NSURL, cost: image.bytesPerRow * image.height)
        return image
    }
}
