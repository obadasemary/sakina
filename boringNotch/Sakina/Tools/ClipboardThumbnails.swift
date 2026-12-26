import AppKit
import ImageIO
import Observation
import SakinaKit

struct ClipboardThumbnail: @unchecked Sendable {
    static let pointSize = CGSize(width: 26, height: 22)
    private static let pixelWidth = 52
    private static let pixelHeight = 44
    private static let longestSide = 4096.0

    let image: CGImage
    let width, height: Int

    init?(_ data: Data) {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, options),
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, options) as? [CFString: Any],
            let width = properties[kCGImagePropertyPixelWidth] as? Int,
            let height = properties[kCGImagePropertyPixelHeight] as? Int, width > 0, height > 0
        else { return nil }
        let scale = max(Double(Self.pixelWidth) / Double(width), Double(Self.pixelHeight) / Double(height))
        let longestSide = min((Double(max(width, height)) * scale).rounded(.up), Self.longestSide)
        let thumbnailOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: longestSide,
        ] as [CFString: Any] as CFDictionary
        guard let small = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions),
            let context = CGContext(
                data: nil, width: Self.pixelWidth, height: Self.pixelHeight, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { return nil }
        let size = CGSize(width: Double(width) * scale, height: Double(height) * scale)
        context.interpolationQuality = .high
        context.draw(small, in: CGRect(
            x: (Double(Self.pixelWidth) - size.width) / 2, y: (Double(Self.pixelHeight) - size.height) / 2,
            width: size.width, height: size.height
        ))
        guard let image = context.makeImage() else { return nil }
        self.image = image
        self.width = width
        self.height = height
    }
}

@MainActor
@Observable
final class ClipboardThumbnails {
    static let shared = ClipboardThumbnails(recorder: ClipboardController.shared.recorder)

    private var thumbnails: [ClipboardItem.ID: ClipboardThumbnail] = [:]
    @ObservationIgnored private var started: Set<ClipboardItem.ID> = []
    private let recorder: ClipboardRecorder

    init(recorder: ClipboardRecorder) {
        self.recorder = recorder
        removeWithItems()
    }

    subscript(id: ClipboardItem.ID) -> ClipboardThumbnail? {
        thumbnails[id]
    }

    func make(for item: ClipboardItem) async {
        guard case .image(let data, _) = item.content, started.insert(item.id).inserted else { return }
        let thumbnail = await Task.detached(priority: .userInitiated) { ClipboardThumbnail(data) }.value
        guard started.contains(item.id) else { return }
        thumbnails[item.id] = thumbnail
    }

    private func removeWithItems() {
        let current = withObservationTracking {
            Set(recorder.history.items.map(\.id))
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.removeWithItems()
            }
        }
        started.formIntersection(current)
        if thumbnails.keys.contains(where: { !current.contains($0) }) {
            thumbnails = thumbnails.filter { current.contains($0.key) }
        }
    }
}
